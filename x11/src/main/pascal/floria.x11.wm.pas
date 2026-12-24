unit Floria.X11.WM;

// Floria.X11.WM
// =============
// High-level Window Manager framework for X11 built upon Floria.X11.Wire,
// Floria.X11.Core, Floria.X11.EWMH, Floria.X11.ICCCM, Floria.X11.RandR,
// Floria.X11.Shape, Floria.X11.Keyboard, and Floria.X11.Cursor.
// Zero dependencies on libxcb*.

interface

uses
  Classes, SysUtils, Contnrs, Math, DateUtils, Generics.Collections,
  Floria.DynLib,
  Floria.X11.Wire,
  Floria.X11.Core,
  Floria.X11.KeySyms,
  Floria.X11.Keyboard,
  Floria.X11.ICCCM,
  Floria.X11.Selection,
  Floria.X11.EWMH,
  Floria.X11.RandR,
  Floria.X11.Shape,
  Floria.X11.Render,
  Floria.X11.Cursor;

const
  X11_ALL_DESKTOPS = UInt32($FFFFFFFF);

  // Upper bound on events handled per pump cycle. Keeps a flood of events from
  // starving the per-cycle tick (and therefore presentation).
  MAX_EVENTS_PER_PUMP = 64;

  // Motif Hints flags
  X11_MWM_HINTS_FUNCTIONS   = 1 shl 0;
  X11_MWM_HINTS_DECORATIONS = 1 shl 1;
  X11_MWM_HINTS_INPUT_MODE  = 1 shl 2;
  X11_MWM_HINTS_STATUS      = 1 shl 3;

  // Motif Functions
  X11_MWM_FUNC_ALL          = 1 shl 0;
  X11_MWM_FUNC_RESIZE       = 1 shl 1;
  X11_MWM_FUNC_MOVE         = 1 shl 2;
  X11_MWM_FUNC_MINIMIZE     = 1 shl 3;
  X11_MWM_FUNC_MAXIMIZE     = 1 shl 4;
  X11_MWM_FUNC_CLOSE        = 1 shl 5;

  // Motif Decorations
  X11_MWM_DECOR_ALL         = 1 shl 0;
  X11_MWM_DECOR_BORDER      = 1 shl 1;
  X11_MWM_DECOR_RESIZEH     = 1 shl 2;
  X11_MWM_DECOR_TITLE       = 1 shl 3;
  X11_MWM_DECOR_MENU        = 1 shl 4;
  X11_MWM_DECOR_MINIMIZE    = 1 shl 5;
  X11_MWM_DECOR_MAXIMIZE    = 1 shl 6;

  X11_NOTIFY_DETAIL_POINTER_ROOT = 6;
  X11_NOTIFY_DETAIL_NONE         = 7;
  X11_NOTIFY_MODE_NORMAL         = 0;
  X11_NOTIFY_MODE_GRAB           = 1;
  X11_NOTIFY_MODE_UNGRAB         = 2;

const
  LIBC_F_SETFL    = 4;
  LIBC_O_NONBLOCK = 2048;
  LIBC_POLLIN     = 1;

type
  pcint = ^cint;
  TPollFD = record
    fd      : cint;
    events  : cshort;
    revents : cshort;
  end;
  PPollFD = ^TPollFD;

function libc_pipe(fds: pcint): cint; cdecl; external 'c' name 'pipe';
function libc_fcntl(fd: cint; cmd: cint; arg: cint): cint; cdecl; external 'c' name 'fcntl';
function libc_close(fd: cint): cint; cdecl; external 'c' name 'close';
function libc_read(fd: cint; buf: Pointer; count: csize_t): cssize_t; cdecl; external 'c' name 'read';
function libc_write(fd: cint; buf: Pointer; count: csize_t): cssize_t; cdecl; external 'c' name 'write';
function libc_poll(fds: PPollFD; nfds: csize_t; timeout: cint): cint; cdecl; external 'c' name 'poll';

type
  TX11MwmHints = Floria.X11.ICCCM.TX11MWMHints;
  PX11MwmHints = ^TX11MwmHints;

  TX11StrutPartial = record
    Left         : UInt32;
    Right        : UInt32;
    Top          : UInt32;
    Bottom       : UInt32;
    LeftStartY   : UInt32;
    LeftEndY     : UInt32;
    RightStartY  : UInt32;
    RightEndY    : UInt32;
    TopStartX    : UInt32;
    TopEndX      : UInt32;
    BottomStartX : UInt32;
    BottomEndX   : UInt32;
    static function Create(): TX11StrutPartial;
    function HasStrut(): Boolean;
  end;
  PX11StrutPartial = ^TX11StrutPartial;

  TX11WMPoint = record
    X : Int32;
    Y : Int32;
    static function Create(const AX, AY: Int32): TX11WMPoint;
  end;

  TX11WMRect = record
    X      : Int32;
    Y      : Int32;
    Width  : Int32;
    Height : Int32;
    static function Create(const AX, AY, AWidth, AHeight: Int32): TX11WMRect;
    function Contains(const APt: TX11WMPoint): Boolean; overload;
    function Contains(const AX, AY: Int32): Boolean; overload;
    function Right(): Int32;
    function Bottom(): Int32;
  end;

  TX11FrameInsets = record
    Left   : Int32;
    Top    : Int32;
    Right  : Int32;
    Bottom : Int32;
    static function Create(const ALeft, ATop, ARight, ABottom: Int32): TX11FrameInsets;
  end;

  TX11FrameMetrics = record
    TitlebarHeight : Int32;
    BorderWidth    : Int32;
    Insets         : TX11FrameInsets;
    static function Create(const ATitlebarHeight: Int32 = 24; const ABorderWidth: Int32 = 1): TX11FrameMetrics;
    function ClientToFrameRect(const AClientRect: TX11WMRect): TX11WMRect;
    function FrameToClientInnerRect(const AFrameRect: TX11WMRect): TX11WMRect;
    function FrameToClientRootRect(const AFrameRect: TX11WMRect): TX11WMRect;
  end;

  TX11WindowStateFlag = (
    wsMinimized,
    wsMaximizedHorz,
    wsMaximizedVert,
    wsFullscreen,
    wsSticky,
    wsAbove,
    wsBelow,
    wsHidden,
    wsFocused,
    wsTiledLeft,
    wsTiledRight,
    wsShaded
  );
  TX11WindowState = set of TX11WindowStateFlag;

  TX11WindowType = (
    wtNormal,
    wtDialog,
    wtDock,
    wtDesktop,
    wtToolbar,
    wtMenu,
    wtDropdownMenu,
    wtPopupMenu,
    wtTooltip,
    wtNotification,
    wtCombo,
    wtDnd,
    wtUtility,
    wtSplash
  );

  TX11DragMode = (
    dmNone,
    dmMove,
    dmResize,
    dmResizeTop,
    dmResizeBottom,
    dmResizeLeft,
    dmResizeRight,
    dmResizeTopLeft,
    dmResizeTopRight,
    dmResizeBottomLeft,
    dmResizeBottomRight
  );

  TX11DragGrabFailureEvent = procedure(const AStatus: Byte) of object;

  TX11WMClient = class;
  TX11FramePaintEvent = procedure(ASender: TObject; AClient: TX11WMClient; const ARect: TX11WMRect) of object;

  TX11Direction = (
    dirLeft,
    dirRight,
    dirUp,
    dirDown
  );

  TX11Monitor = class
  private
    FName       : string;
    FRect       : TX11WMRect;
    FWorkarea   : TX11WMRect;
    FIsPrimary  : Boolean;
    FIndex      : Int32;
    FStrut      : TX11StrutPartial;
  public
    constructor Create(const AName: string; const ARect: TX11WMRect; const AIsPrimary: Boolean = False; const AIndex: Int32 = 0);
    destructor Destroy(); override;

    function Contains(const AX, AY: Int32): Boolean; overload;
    function Contains(const APt: TX11WMPoint): Boolean; overload;
    function IntersectionArea(const ARect: TX11WMRect): Int32;
    procedure ResetWorkarea();
    procedure ApplyStrut(const AStrut: TX11StrutPartial; const AScreenWidth, AScreenHeight: Int32);

    property Name       : string          read FName write FName;
    property Rect       : TX11WMRect      read FRect write FRect;
    property Workarea   : TX11WMRect      read FWorkarea write FWorkarea;
    property IsPrimary  : Boolean         read FIsPrimary write FIsPrimary;
    property Index      : Int32           read FIndex write FIndex;
    property Strut      : TX11StrutPartial read FStrut write FStrut;
  end;

  TX11WMClient = class
  private
    FManager             : TObject; // TX11WindowManager
    FClientWindow        : UInt32;
    FFrameWindow         : UInt32;
    FResizeWindow        : UInt32;
    FTitle               : string;
    FWindowClass         : string;
    FWindowInstance      : string;
    FPid                 : UInt32;
    FDesktop             : Int32;
    FWindowType          : TX11WindowType;
    FState               : TX11WindowState;
    FCurrentRect         : TX11WMRect;
    FRestoredRect        : TX11WMRect;
    FUnshadedHeight      : Int32;
    FIconGeometry        : TX11WMRect;
    FMinSize             : TX11WMPoint;
    FMaxSize             : TX11WMPoint;
    FBaseSize            : TX11WMPoint;
    FSizeInc             : TX11WMPoint;
    FSupportsDeleteWindow: Boolean;
    FSupportsTakeFocus   : Boolean;
    FIsReparented        : Boolean;
    FOverrideRedirect    : Boolean;
    FBorderless          : Boolean;
    FTransientFor        : UInt32;
    FHasUserPosition     : Boolean;
    FHasProgramPosition  : Boolean;
    FWinGravity          : UInt32;
    FStrut               : TX11StrutPartial;
    FCanResize           : Boolean;
    FCanMaximize         : Boolean;
    FCanMinimize         : Boolean;
    FCanClose            : Boolean;
    FHasMaximizeButton   : Boolean;
    FHasMinimizeButton   : Boolean;
    FHasCloseButton      : Boolean;
    FExtendedClientArea  : Boolean;
    FControlsWindow      : UInt32;
    FIgnoreUnmap         : Int32;
  public
    constructor Create(const AClientWin: UInt32; const AManager: TObject);
    destructor Destroy(); override;

    procedure Activate();
    procedure Close();
    procedure Maximize();
    procedure Restore();
    procedure TileLeft();
    procedure TileRight();
    procedure Minimize();
    procedure Unminimize();
    procedure SetFullscreen(const AFullscreen: Boolean);
    procedure Move(const AX, AY: Int32);
    procedure Resize(const AWidth, AHeight: Int32);
    procedure SetGeometry(const AX, AY, AWidth, AHeight: Int32);
    procedure SetDesktop(const ADesktopIndex: Int32);
    procedure SetSticky(const ASticky: Boolean);
    procedure UpdateEWMHState();

    function ConstrainSize(const AWidth, AHeight: Int32): TX11WMPoint;
    function ShouldBeVisibleOnDesktop(const ACurrentDesktop: Int32): Boolean;
    function TitlebarRect(): TX11WMRect;
    function IsMenu(): Boolean;
    function IsDecorated(): Boolean;
    function CurrentMonitor(): TX11Monitor;

    property ClientWindow        : UInt32           read FClientWindow;
    property FrameWindow         : UInt32           read FFrameWindow write FFrameWindow;
    property ResizeWindow        : UInt32           read FResizeWindow write FResizeWindow;
    property Title               : string           read FTitle write FTitle;
    property WindowClass         : string           read FWindowClass write FWindowClass;
    property WindowInstance      : string           read FWindowInstance write FWindowInstance;
    property Pid                 : UInt32           read FPid write FPid;
    property Desktop             : Int32            read FDesktop write SetDesktop;
    property WindowType          : TX11WindowType   read FWindowType write FWindowType;
    property State               : TX11WindowState  read FState write FState;
    property CurrentRect         : TX11WMRect       read FCurrentRect write FCurrentRect;
    property RestoredRect        : TX11WMRect       read FRestoredRect write FRestoredRect;
    property UnshadedHeight      : Int32            read FUnshadedHeight write FUnshadedHeight;
    property IconGeometry        : TX11WMRect       read FIconGeometry write FIconGeometry;
    property MinSize             : TX11WMPoint      read FMinSize write FMinSize;
    property MaxSize             : TX11WMPoint      read FMaxSize write FMaxSize;
    property BaseSize            : TX11WMPoint      read FBaseSize write FBaseSize;
    property SizeInc             : TX11WMPoint      read FSizeInc write FSizeInc;
    property SupportsDeleteWindow: Boolean          read FSupportsDeleteWindow write FSupportsDeleteWindow;
    property SupportsTakeFocus   : Boolean          read FSupportsTakeFocus write FSupportsTakeFocus;
    property IsReparented        : Boolean          read FIsReparented write FIsReparented;
    property OverrideRedirect    : Boolean          read FOverrideRedirect write FOverrideRedirect;
    property Borderless          : Boolean          read FBorderless write FBorderless;
    property TransientFor        : UInt32           read FTransientFor write FTransientFor;
    property HasUserPosition     : Boolean          read FHasUserPosition write FHasUserPosition;
    property HasProgramPosition  : Boolean          read FHasProgramPosition write FHasProgramPosition;
    property WinGravity          : UInt32           read FWinGravity write FWinGravity;
    property Strut               : TX11StrutPartial read FStrut write FStrut;
    property CanResize           : Boolean          read FCanResize write FCanResize;
    property CanMaximize         : Boolean          read FCanMaximize write FCanMaximize;
    property CanMinimize         : Boolean          read FCanMinimize write FCanMinimize;
    property CanClose            : Boolean          read FCanClose write FCanClose;
    property HasMaximizeButton   : Boolean          read FHasMaximizeButton write FHasMaximizeButton;
    property HasMinimizeButton   : Boolean          read FHasMinimizeButton write FHasMinimizeButton;
    property HasCloseButton      : Boolean          read FHasCloseButton write FHasCloseButton;
    property ExtendedClientArea  : Boolean          read FExtendedClientArea write FExtendedClientArea;
    property ControlsWindow      : UInt32           read FControlsWindow write FControlsWindow;
    property IgnoreUnmap         : Int32            read FIgnoreUnmap write FIgnoreUnmap;
  end;

  TX11WindowManager = class
  private
    FConn              : TX11Connection;
    FScreenInfo        : TX11ScreenInfo;
    FHasScreen         : Boolean;
    FScreenNum         : Int32;
    FScreenWidth       : Int32;
    FScreenHeight      : Int32;
    FRootWindow        : UInt32;
    FEwmh              : TX11EwmhConnection;
    FEwmhInitialized   : Boolean;
    FWMCheckWindow     : UInt32;
    FWMName            : string;
    FFrameMetrics      : TX11FrameMetrics;
    FClients           : TObjectList;
    FActiveClient      : TX11WMClient;
    FDesktopCount      : Int32;
    FCurrentDesktop    : Int32;
    FDesktopNames      : TStringList;
    FIsRunning         : Boolean;
    FShutdownRequested : Boolean;
    FWakeupPipe        : array[0..1] of cint;
    FWakeupPipeValid   : Boolean;
    FTickIntervalMs    : Int32;

    FKeycodeTab        : Byte;
    FKeycodeSpace      : Byte;
    FKeycodeLeft       : Byte;
    FKeycodeRight      : Byte;
    FKeycodeUp         : Byte;
    FKeycodeDown       : Byte;
    FKeycodeEscape     : Byte;
    FKeycodeReturn     : Byte;
    FKeycodeAltL       : Byte;
    FKeycodeD          : Byte;
    FKeycodeAltR       : Byte;
    FKeycode1          : Byte;
    FKeycode2          : Byte;
    FKeycode3          : Byte;
    FKeycode4          : Byte;
    FModAlt            : UInt16;
    FModSuper          : UInt16;
    FModNumLock        : UInt16;
    FModCapsLock       : UInt16;
    FKeyBindingsValid  : Boolean;
    FSyncingFocus      : Boolean;
    FMruClients        : TList<TX11WMClient>;
    FWorkarea          : TX11WMRect;
    FMonitors          : TObjectList;
    FPrimaryMonitor    : TX11Monitor;
    FRandRInfo         : TX11RandRInfo;
    FRandRAvailable    : Boolean;
    FRandREventBase    : Byte;
    FRandRErrorBase    : Byte;
    FShapeInfo         : TX11ShapeInfo;
    FRenderInfo        : TX11RenderInfo;
    FShmInfo           : TX11ShmInfo;

    FAtomWMDeleteWindow               : UInt32;
    FAtomWMTakeFocus                  : UInt32;
    FAtomMotifWmHints                 : UInt32;
    FAtomNetWmStrut                   : UInt32;
    FAtomNetWmStrutPartial            : UInt32;
    FAtomWMChangeState                : UInt32;
    FAtomWMState                      : UInt32;
    FAtomNetWmExtendedClientArea      : UInt32;
    FAtomNetWmStateExtendedClientArea : UInt32;
    FAtomNetWmWindowControlsInset     : UInt32;

    FDragClient          : TX11WMClient;
    FDragMode            : TX11DragMode;
    FDragStartPointer    : TX11WMPoint;
    FDragStartRect       : TX11WMRect;
    FDragGrabFailureHook : TX11DragGrabFailureEvent;

    FCursorCtx               : TX11CursorContext;
    FCursorNormal            : UInt32;
    FCursorMove              : UInt32;
    FCursorResizeLeft        : UInt32;
    FCursorResizeRight       : UInt32;
    FCursorResizeTop         : UInt32;
    FCursorResizeBottom      : UInt32;
    FCursorResizeTopLeft     : UInt32;
    FCursorResizeTopRight    : UInt32;
    FCursorResizeBottomLeft  : UInt32;
    FCursorResizeBottomRight : UInt32;
    FCurrentRootCursor       : UInt32;

    FOnFramePaint : TX11FramePaintEvent;

    procedure InitCursors();
    function LoadCursor(const ANames: array of string): UInt32;
    procedure RefreshEWMHClientList();
    procedure RefreshEWMHActiveWindow();
    procedure RefreshEWMHDesktop();
    procedure RefreshEWMHWorkarea();
    procedure SetWorkarea(const AWorkarea: TX11WMRect);
    procedure ReadClientProperties(const AClient: TX11WMClient);
    function CreateFrameWindow(const AClient: TX11WMClient; const ARect: TX11WMRect): UInt32;
    procedure SetInputShapeMargin(AWindow: UInt32; AX, AY, AWidth, AHeight, AMargin: Int32);
  protected
    procedure DoOnClientMapped(const AClient: TX11WMClient); virtual;
    procedure DoOnClientUnmapped(const AClient: TX11WMClient); virtual;
    procedure DoOnClientActivated(const AClient: TX11WMClient); virtual;
    procedure DoOnClientConfigure(const AClient: TX11WMClient); virtual;
    procedure DoOnClientMinimized(const AClient: TX11WMClient); virtual;
    procedure DoOnClientRestored(const AClient: TX11WMClient); virtual;
    procedure DoOnBeforeClientStateChange(const AClient: TX11WMClient); virtual;
    procedure DoOnClientMaximized(const AClient: TX11WMClient; const AOldRect: TX11WMRect); virtual;
    procedure DoOnClientRestoredFromMaximized(const AClient: TX11WMClient; const AOldRect: TX11WMRect); virtual;
    procedure DoOnClientTiled(const AClient: TX11WMClient; const AOldRect: TX11WMRect); virtual;
    procedure DoOnClientRestoredFromTiled(const AClient: TX11WMClient; const AOldRect: TX11WMRect); virtual;
    procedure DoOnDesktopChanged(const AOldDesktop, ANewDesktop: Int32); virtual;
    procedure DoOnWorkareaChanged(const AOldWorkarea, ANewWorkarea: TX11WMRect); virtual;
    procedure DoOnFramePaint(const AClient: TX11WMClient; const ARect: TX11WMRect); virtual;
    procedure DoOnClientPropertiesChanged(const AClient: TX11WMClient); virtual;
  public
    constructor Create(AConn: TX11Connection = nil; const AScreenNum: Int32 = 0);
    destructor Destroy(); override;

    function ClaimOwnership(): Boolean; virtual;
    procedure InitEWMH();
    procedure UpdateAllowedActions(const AClient: TX11WMClient);
    procedure ScanWindows(); virtual;
    function ManageWindow(const AWindow: UInt32): TX11WMClient;
    procedure UnmanageWindow(const AClient: TX11WMClient);
    function FindClient(const AWindow: UInt32): TX11WMClient;
    function FindClientByClientWindow(const AWindow: UInt32): TX11WMClient;
    function FindClientByFrameWindow(const AWindow: UInt32): TX11WMClient;
    function FindClientByResizeWindow(const AWindow: UInt32): TX11WMClient;

    function ProcessRawEvent(const ARaw: TBytes): Boolean; virtual;
    function ProcessEvent(const AEvent: TX11Event): Boolean; virtual;
    procedure Run(); virtual;
    procedure Stop();
    procedure RequestShutdown();
    procedure CreateWakeupPipe();
    procedure CloseWakeupPipe();
    procedure DrainWakeupPipe();
    function PumpEventsOnce(const ATimeoutMs: Int32): Boolean;
    procedure DoOnTick(const AElapsedMs: Int32); virtual;
    property ShutdownRequested : Boolean read FShutdownRequested;
    property TickIntervalMs    : Int32 read FTickIntervalMs write FTickIntervalMs;

    procedure ResolveKeyBindings();
    function KeysymToKeycode(const AKeysym: UInt32): Byte;
    function KeycodeToModifierMask(const AKeycode: Byte): UInt16;
    procedure RebindGlobalKeys(); virtual;
    property KeycodeTab        : Byte   read FKeycodeTab;
    property KeycodeSpace      : Byte   read FKeycodeSpace;
    property KeycodeLeft       : Byte   read FKeycodeLeft;
    property KeycodeRight      : Byte   read FKeycodeRight;
    property KeycodeUp         : Byte   read FKeycodeUp;
    property KeycodeDown       : Byte   read FKeycodeDown;
    property KeycodeEscape     : Byte   read FKeycodeEscape;
    property KeycodeReturn     : Byte   read FKeycodeReturn;
    property KeycodeAltL       : Byte   read FKeycodeAltL;
    property KeycodeD          : Byte   read FKeycodeD;
    property KeycodeAltR       : Byte   read FKeycodeAltR;
    property Keycode1          : Byte   read FKeycode1;
    property Keycode2          : Byte   read FKeycode2;
    property Keycode3          : Byte   read FKeycode3;
    property Keycode4          : Byte   read FKeycode4;
    property ModAlt            : UInt16 read FModAlt;
    property ModSuper          : UInt16 read FModSuper;
    property ModNumLock        : UInt16 read FModNumLock;
    property ModCapsLock       : UInt16 read FModCapsLock;
    property KeyBindingsValid  : Boolean read FKeyBindingsValid;

    procedure SwitchDesktop(const ANewDesktop: Int32);
    procedure SetDesktopCount(const ACount: Int32);
    procedure SetActiveClient(const AClient: TX11WMClient);
    procedure SyncActiveClientFromFocus(const AClient: TX11WMClient); virtual;
    property SyncingFocus : Boolean read FSyncingFocus write FSyncingFocus;

    procedure TouchMru(const AClient: TX11WMClient);
    procedure RemoveFromMru(const AClient: TX11WMClient);
    property MruClients : TList<TX11WMClient> read FMruClients;
    procedure RecomputeWorkareas();
    procedure RecomputeWorkarea();

    function RefreshMonitors(): Boolean;
    procedure DoOnMonitorsChanged(); virtual;
    function GetMonitorCount(): Int32;
    function GetMonitor(const AIndex: Int32): TX11Monitor;
    function MonitorForPoint(const AX, AY: Int32): TX11Monitor;
    function MonitorForRect(const ARect: TX11WMRect): TX11Monitor;
    function MonitorForClient(const AClient: TX11WMClient): TX11Monitor;
    function AdjacentMonitor(const ACurrent: TX11Monitor; const ADirection: TX11Direction): TX11Monitor;
    procedure MoveClientToMonitor(const AClient: TX11WMClient; const ATargetMonitor: TX11Monitor);

    function ConstrainFrameToWorkingDisplay(const AFrameRect: TX11WMRect; const AClient: TX11WMClient = nil): TX11WMRect; virtual;
    function CreateResizeWindow(const AClient: TX11WMClient; const ARect: TX11WMRect): UInt32;
    procedure ReparentClient(const AClient: TX11WMClient);
    procedure UnparentClient(const AClient: TX11WMClient);
    procedure SendSyntheticConfigureNotify(const AClient: TX11WMClient);
    procedure UpdateFrameExtents(const AClient: TX11WMClient);

    procedure BeginDrag(const AClient: TX11WMClient; const AMode: TX11DragMode; const ARootX, ARootY: Int32); virtual;
    procedure UpdateDrag(const ARootX, ARootY: Int32); virtual;
    procedure UpdateDragOrigin(const ARootX, ARootY: Int32; const ARect: TX11WMRect);
    procedure EndDrag(); virtual;
    property OnDragGrabFailed : TX11DragGrabFailureEvent read FDragGrabFailureHook write FDragGrabFailureHook;

    function CursorForDragMode(const AMode: TX11DragMode): UInt32; virtual;
    procedure SetWindowCursor(const AWindow: UInt32; const ACursor: UInt32);

    property Connection        : TX11Connection    read FConn;
    property ScreenInfo        : TX11ScreenInfo    read FScreenInfo;
    property HasScreen         : Boolean           read FHasScreen;
    property ScreenWidth       : Int32             read FScreenWidth;
    property ScreenHeight      : Int32             read FScreenHeight;
    property ScreenNum         : Int32             read FScreenNum;
    property RootWindow        : UInt32            read FRootWindow;
    property WMCheckWindow     : UInt32            read FWMCheckWindow;
    property WMName            : string            read FWMName write FWMName;
    property FrameMetrics      : TX11FrameMetrics  read FFrameMetrics write FFrameMetrics;
    property Clients           : TObjectList       read FClients;
    property ActiveClient      : TX11WMClient      read FActiveClient write SetActiveClient;
    property DesktopCount      : Int32             read FDesktopCount write SetDesktopCount;
    property CurrentDesktop    : Int32             read FCurrentDesktop;
    property DesktopNames      : TStringList       read FDesktopNames;
    property Workarea          : TX11WMRect        read FWorkarea write SetWorkarea;
    property IsRunning         : Boolean           read FIsRunning;
    property DragMode          : TX11DragMode      read FDragMode;
    property DragClient        : TX11WMClient      read FDragClient;
    property AtomWMDeleteWindow    : UInt32        read FAtomWMDeleteWindow;
    property AtomWMTakeFocus       : UInt32        read FAtomWMTakeFocus;
    property AtomMotifWmHints      : UInt32        read FAtomMotifWmHints;
    property AtomNetWmStrut        : UInt32        read FAtomNetWmStrut;
    property AtomNetWmStrutPartial : UInt32        read FAtomNetWmStrutPartial;
    property AtomWMChangeState     : UInt32        read FAtomWMChangeState;
    property AtomWMState           : UInt32        read FAtomWMState;
    property AtomNetWmExtendedClientArea      : UInt32 read FAtomNetWmExtendedClientArea;
    property AtomNetWmStateExtendedClientArea : UInt32 read FAtomNetWmStateExtendedClientArea;
    property AtomNetWmWindowControlsInset     : UInt32 read FAtomNetWmWindowControlsInset;
    property Ewmh                  : TX11EwmhConnection read FEwmh write FEwmh;
    property EwmhInitialized       : Boolean            read FEwmhInitialized write FEwmhInitialized;
    property Monitors              : TObjectList        read FMonitors;
    property PrimaryMonitor        : TX11Monitor        read FPrimaryMonitor;
    property MonitorCount          : Int32              read GetMonitorCount;
    property RandRInfo             : TX11RandRInfo      read FRandRInfo;
    property RandRAvailable        : Boolean            read FRandRAvailable;
    property ShapeInfo             : TX11ShapeInfo      read FShapeInfo;

    property CursorNormal      : UInt32            read FCursorNormal;
    property CursorMove        : UInt32            read FCursorMove;
    property CursorResizeLeft  : UInt32            read FCursorResizeLeft;
    property CursorResizeRight : UInt32            read FCursorResizeRight;
    property CursorResizeTop   : UInt32            read FCursorResizeTop;
    property CursorResizeBottom: UInt32            read FCursorResizeBottom;
    property CursorResizeTopLeft    : UInt32       read FCursorResizeTopLeft;
    property CursorResizeTopRight   : UInt32       read FCursorResizeTopRight;
    property CursorResizeBottomLeft : UInt32       read FCursorResizeBottomLeft;
    property CursorResizeBottomRight: UInt32       read FCursorResizeBottomRight;
    property CurrentRootCursor : UInt32            read FCurrentRootCursor write FCurrentRootCursor;

    property OnFramePaint      : TX11FramePaintEvent read FOnFramePaint write FOnFramePaint;
  end;

function InternAtom(AConn: TX11Connection; const AName: string): UInt32;

implementation

function InternAtom(AConn: TX11Connection; const AName: string): UInt32;
var
  Res: TX11UInt32Array;
begin
  Result := 0;
  if (AConn = nil) or (not AConn.Connected) or (AName = '') then Exit;
  Res := X11InternAtomsBatch(AConn, [AName]);
  if Length(Res) > 0 then
    Result := Res[0];
end;

static function TX11StrutPartial.Create(): TX11StrutPartial;
begin
  FillByte(Result, SizeOf(Result), 0);
end;

function TX11StrutPartial.HasStrut(): Boolean;
begin
  Result := (Left > 0) or (Right > 0) or (Top > 0) or (Bottom > 0);
end;

// ============================================================================
// TX11WMPoint
// ============================================================================

static function TX11WMPoint.Create(const AX, AY: Int32): TX11WMPoint;
begin
  Result.X := AX;
  Result.Y := AY;
end;

// ============================================================================
// TX11WMRect
// ============================================================================

static function TX11WMRect.Create(const AX, AY, AWidth, AHeight: Int32): TX11WMRect;
begin
  Result.X := AX;
  Result.Y := AY;
  Result.Width := AWidth;
  Result.Height := AHeight;
end;

function TX11WMRect.Contains(const APt: TX11WMPoint): Boolean;
begin
  Result := (APt.X >= X) and (APt.X < X + Width) and
            (APt.Y >= Y) and (APt.Y < Y + Height);
end;

function TX11WMRect.Contains(const AX, AY: Int32): Boolean;
begin
  Result := (AX >= X) and (AX < X + Width) and
            (AY >= Y) and (AY < Y + Height);
end;

function TX11WMRect.Right(): Int32;
begin
  Result := X + Width;
end;

function TX11WMRect.Bottom(): Int32;
begin
  Result := Y + Height;
end;

// ============================================================================
// TX11FrameInsets
// ============================================================================

static function TX11FrameInsets.Create(const ALeft, ATop, ARight, ABottom: Int32): TX11FrameInsets;
begin
  Result.Left := ALeft;
  Result.Top := ATop;
  Result.Right := ARight;
  Result.Bottom := ABottom;
end;

// ============================================================================
// TX11FrameMetrics
// ============================================================================

static function TX11FrameMetrics.Create(const ATitlebarHeight: Int32 = 24; const ABorderWidth: Int32 = 1): TX11FrameMetrics;
begin
  Result.TitlebarHeight := ATitlebarHeight;
  Result.BorderWidth := ABorderWidth;
  Result.Insets.Left := ABorderWidth;
  Result.Insets.Top := ATitlebarHeight + ABorderWidth;
  Result.Insets.Right := ABorderWidth;
  Result.Insets.Bottom := ABorderWidth;
end;

function TX11FrameMetrics.ClientToFrameRect(const AClientRect: TX11WMRect): TX11WMRect;
begin
  Result.X := AClientRect.X - Insets.Left;
  Result.Y := AClientRect.Y - Insets.Top;
  Result.Width := AClientRect.Width + Insets.Left + Insets.Right;
  Result.Height := AClientRect.Height + Insets.Top + Insets.Bottom;
end;

function TX11FrameMetrics.FrameToClientInnerRect(const AFrameRect: TX11WMRect): TX11WMRect;
begin
  Result.X := Insets.Left;
  Result.Y := Insets.Top;
  Result.Width := AFrameRect.Width - (Insets.Left + Insets.Right);
  if Result.Width < 1 then Result.Width := 1;
  Result.Height := AFrameRect.Height - (Insets.Top + Insets.Bottom);
  if Result.Height < 1 then Result.Height := 1;
end;

function TX11FrameMetrics.FrameToClientRootRect(const AFrameRect: TX11WMRect): TX11WMRect;
begin
  Result.X := AFrameRect.X + Insets.Left;
  Result.Y := AFrameRect.Y + Insets.Top;
  Result.Width := AFrameRect.Width - (Insets.Left + Insets.Right);
  if Result.Width < 1 then Result.Width := 1;
  Result.Height := AFrameRect.Height - (Insets.Top + Insets.Bottom);
  if Result.Height < 1 then Result.Height := 1;
end;

// ============================================================================
// TX11Monitor
// ============================================================================

constructor TX11Monitor.Create(const AName: string; const ARect: TX11WMRect; const AIsPrimary: Boolean = False; const AIndex: Int32 = 0);
begin
  inherited Create();
  FName := AName;
  FRect := ARect;
  FWorkarea := ARect;
  FIsPrimary := AIsPrimary;
  FIndex := AIndex;
  FillByte(FStrut, SizeOf(FStrut), 0);
end;

destructor TX11Monitor.Destroy();
begin
  inherited Destroy();
end;

function TX11Monitor.Contains(const AX, AY: Int32): Boolean;
begin
  Result := (AX >= FRect.X) and (AX < FRect.Right()) and (AY >= FRect.Y) and (AY < FRect.Bottom());
end;

function TX11Monitor.Contains(const APt: TX11WMPoint): Boolean;
begin
  Result := Contains(APt.X, APt.Y);
end;

function TX11Monitor.IntersectionArea(const ARect: TX11WMRect): Int32;
var
  ix1, iy1, ix2, iy2: Int32;
begin
  ix1 := Max(FRect.X, ARect.X);
  iy1 := Max(FRect.Y, ARect.Y);
  ix2 := Min(FRect.Right(), ARect.Right());
  iy2 := Min(FRect.Bottom(), ARect.Bottom());
  if (ix2 > ix1) and (iy2 > iy1) then
    Result := (ix2 - ix1) * (iy2 - iy1)
  else
    Result := 0;
end;

procedure TX11Monitor.ResetWorkarea();
begin
  FWorkarea := FRect;
  FillByte(FStrut, SizeOf(FStrut), 0);
end;

procedure TX11Monitor.ApplyStrut(const AStrut: TX11StrutPartial; const AScreenWidth, AScreenHeight: Int32);
var
  MonRight, MonBottom: Int32;
  StrutTopH, StrutBottomH, StrutLeftW, StrutRightW: Int32;
  EffTopStartX, EffTopEndX: UInt32;
  EffBottomStartX, EffBottomEndX: UInt32;
  EffLeftStartY, EffLeftEndY: UInt32;
  EffRightStartY, EffRightEndY: UInt32;
begin
  MonRight := FRect.Right();
  MonBottom := FRect.Bottom();

  // 1. Top Strut
  if AStrut.Top > 0 then
  begin
    EffTopStartX := AStrut.TopStartX;
    EffTopEndX := AStrut.TopEndX;
    if (EffTopStartX = 0) and (EffTopEndX = 0) then
      EffTopEndX := AScreenWidth - 1;

    if (Int32(EffTopStartX) < MonRight) and (Int32(EffTopEndX) >= FRect.X) then
    begin
      if Int32(AStrut.Top) > FRect.Y then
      begin
        StrutTopH := Min(Int32(AStrut.Top) - FRect.Y, FRect.Height);
        if StrutTopH > Int32(FStrut.Top) then
          FStrut.Top := StrutTopH;
      end;
    end;
  end;

  // 2. Bottom Strut
  if AStrut.Bottom > 0 then
  begin
    EffBottomStartX := AStrut.BottomStartX;
    EffBottomEndX := AStrut.BottomEndX;
    if (EffBottomStartX = 0) and (EffBottomEndX = 0) then
      EffBottomEndX := AScreenWidth - 1;

    if (Int32(EffBottomStartX) < MonRight) and (Int32(EffBottomEndX) >= FRect.X) then
    begin
      if (AScreenHeight - Int32(AStrut.Bottom)) < MonBottom then
      begin
        StrutBottomH := Min(MonBottom - Max(FRect.Y, AScreenHeight - Int32(AStrut.Bottom)), FRect.Height);
        if StrutBottomH > Int32(FStrut.Bottom) then
          FStrut.Bottom := StrutBottomH;
      end;
    end;
  end;

  // 3. Left Strut
  if AStrut.Left > 0 then
  begin
    EffLeftStartY := AStrut.LeftStartY;
    EffLeftEndY := AStrut.LeftEndY;
    if (EffLeftStartY = 0) and (EffLeftEndY = 0) then
      EffLeftEndY := AScreenHeight - 1;

    if (Int32(EffLeftStartY) < MonBottom) and (Int32(EffLeftEndY) >= FRect.Y) then
    begin
      if Int32(AStrut.Left) > FRect.X then
      begin
        StrutLeftW := Min(Int32(AStrut.Left) - FRect.X, FRect.Width);
        if StrutLeftW > Int32(FStrut.Left) then
          FStrut.Left := StrutLeftW;
      end;
    end;
  end;

  // 4. Right Strut
  if AStrut.Right > 0 then
  begin
    EffRightStartY := AStrut.RightStartY;
    EffRightEndY := AStrut.RightEndY;
    if (EffRightStartY = 0) and (EffRightEndY = 0) then
      EffRightEndY := AScreenHeight - 1;

    if (Int32(EffRightStartY) < MonBottom) and (Int32(EffRightEndY) >= FRect.Y) then
    begin
      if (AScreenWidth - Int32(AStrut.Right)) < MonRight then
      begin
        StrutRightW := Min(MonRight - Max(FRect.X, AScreenWidth - Int32(AStrut.Right)), FRect.Width);
        if StrutRightW > Int32(FStrut.Right) then
          FStrut.Right := StrutRightW;
      end;
    end;
  end;

  // Recompute workarea from accumulated monitor struts
  FWorkarea.X := FRect.X + FStrut.Left;
  FWorkarea.Y := FRect.Y + FStrut.Top;
  FWorkarea.Width := Max(100, FRect.Width - Int32(FStrut.Left + FStrut.Right));
  FWorkarea.Height := Max(100, FRect.Height - Int32(FStrut.Top + FStrut.Bottom));
end;

// ============================================================================
// TX11WMClient
// ============================================================================

constructor TX11WMClient.Create(const AClientWin: UInt32; const AManager: TObject);
begin
  inherited Create();
  FManager := AManager;
  FClientWindow := AClientWin;
  FFrameWindow := 0;
  FTitle := '';
  FWindowClass := '';
  FWindowInstance := '';
  FPid := 0;
  FDesktop := 0;
  FWindowType := wtNormal;
  FState := [];
  FCurrentRect := TX11WMRect.Create(0, 0, 100, 100);
  FRestoredRect := FCurrentRect;
  FUnshadedHeight := 0;
  FIconGeometry := TX11WMRect.Create(0, 0, 0, 0);
  FMinSize := TX11WMPoint.Create(0, 0);
  FMaxSize := TX11WMPoint.Create(0, 0);
  FBaseSize := TX11WMPoint.Create(0, 0);
  FSizeInc := TX11WMPoint.Create(1, 1);
  FSupportsDeleteWindow := False;
  FSupportsTakeFocus := False;
  FIsReparented := False;
  FOverrideRedirect := False;
  FBorderless := False;
  FTransientFor := 0;
  FHasUserPosition := False;
  FHasProgramPosition := False;
  FWinGravity := 1;
  FStrut := TX11StrutPartial.Create();
  FCanResize := True;
  FCanMaximize := True;
  FCanMinimize := True;
  FCanClose := True;
  FHasMaximizeButton := True;
  FHasMinimizeButton := True;
  FHasCloseButton := True;
  FExtendedClientArea := False;
  FControlsWindow := 0;
  FIgnoreUnmap := 0;
end;

destructor TX11WMClient.Destroy();
destructor TX11WMClient.Destroy();
begin
  if (FManager <> nil) and (TX11WindowManager(FManager).Connection <> nil) then
  begin
    if FControlsWindow <> 0 then
    begin
      X11DestroyWindow(TX11WindowManager(FManager).Connection, FControlsWindow);
      FControlsWindow := 0;
    end;
    if FResizeWindow <> 0 then
    begin
      X11DestroyWindow(TX11WindowManager(FManager).Connection, FResizeWindow);
      FResizeWindow := 0;
    end;
  end;
  inherited Destroy();
end;


procedure TX11WMClient.UpdateEWMHState();
var
  Wm: TX11WindowManager;
  NetStates: array[0..15] of UInt32;
  Count: Int32;
  WmStateData: array[0..1] of UInt32;
begin
  if (FManager = nil) or (FClientWindow = 0) then Exit;
  Wm := TX11WindowManager(FManager);
  if Wm.Connection = nil then Exit;

  if Wm.AtomWMState <> 0 then
  begin
    if wsMinimized in FState then
      WmStateData[0] := X11_ICCCM_WM_STATE_ICONIC
    else
      WmStateData[0] := X11_ICCCM_WM_STATE_NORMAL;
    WmStateData[1] := 0;
    X11ChangeProperty(Wm.Connection, FClientWindow, Wm.AtomWMState, Wm.AtomWMState, 32, @WmStateData[0], 2);
  end;

  if Wm.EwmhInitialized and (Wm.Ewmh <> nil) then
  begin
    Count := 0;
    if wsMaximizedHorz in FState then
    begin
      NetStates[Count] := Wm.Ewmh._NET_WM_STATE_MAXIMIZED_HORZ;
      Inc(Count);
    end;
    if wsMaximizedVert in FState then
    begin
      NetStates[Count] := Wm.Ewmh._NET_WM_STATE_MAXIMIZED_VERT;
      Inc(Count);
    end;
    if wsFullscreen in FState then
    begin
      NetStates[Count] := Wm.Ewmh._NET_WM_STATE_FULLSCREEN;
      Inc(Count);
    end;
    if wsMinimized in FState then
    begin
      NetStates[Count] := Wm.Ewmh._NET_WM_STATE_HIDDEN;
      Inc(Count);
    end;
    if wsAbove in FState then
    begin
      NetStates[Count] := Wm.Ewmh._NET_WM_STATE_ABOVE;
      Inc(Count);
    end;
    if wsBelow in FState then
    begin
      NetStates[Count] := Wm.Ewmh._NET_WM_STATE_BELOW;
      Inc(Count);
    end;
    if wsSticky in FState then
    begin
      NetStates[Count] := Wm.Ewmh._NET_WM_STATE_STICKY;
      Inc(Count);
    end;
    if wsShaded in FState then
    begin
      NetStates[Count] := Wm.Ewmh._NET_WM_STATE_SHADED;
      Inc(Count);
    end;
    if FExtendedClientArea and (Wm.AtomNetWmStateExtendedClientArea <> 0) then
    begin
      NetStates[Count] := Wm.AtomNetWmStateExtendedClientArea;
      Inc(Count);
    end;

    if Count > 0 then
      X11ChangeProperty(Wm.Connection, FClientWindow, Wm.Ewmh._NET_WM_STATE, X11_ATOM_ATOM, 32, @NetStates[0], UInt32(Count))
    else
      X11DeleteProperty(Wm.Connection, FClientWindow, Wm.Ewmh._NET_WM_STATE);
  end;
  Wm.Connection.Flush();
end;

procedure TX11WMClient.Activate();
var
  Wm: TX11WindowManager;
  WinToRaise: UInt32;
  Vals1: array[0..0] of UInt32;
  Vals2: array[0..1] of UInt32;
  OldCli, TransCli: TX11WMClient;
  WasMinimized: Boolean;
  I: Int32;
begin
  WasMinimized := wsMinimized in FState;
  Wm := nil;
  if FManager <> nil then Wm := TX11WindowManager(FManager);

  if WasMinimized then
  begin
    Exclude(FState, wsMinimized);
    if (Wm <> nil) and (Wm.Connection <> nil) then
    begin
      if FIsReparented and (FFrameWindow <> 0) then
        X11MapWindow(Wm.Connection, FFrameWindow);
      X11MapWindow(Wm.Connection, FClientWindow);
      if (FResizeWindow <> 0) and not ((wsMaximizedHorz in FState) or (wsFullscreen in FState)) then
      begin
        X11MapWindow(Wm.Connection, FResizeWindow);
        if FFrameWindow <> 0 then
        begin
          Vals2[0] := FFrameWindow;
          Vals2[1] := X11_STACK_BELOW;
          X11ConfigureWindow(Wm.Connection, FResizeWindow, X11_CONFIG_SIBLING or X11_CONFIG_STACK_MODE, Vals2);
        end;
      end;
    end;
    UpdateEWMHState();
    if (Wm <> nil) and (Wm.Clients <> nil) then
    begin
      for I := 0 to Wm.Clients.Count - 1 do
      begin
        TransCli := TX11WMClient(Wm.Clients[I]);
        if (TransCli <> Self) and (TransCli.TransientFor = FClientWindow) and
           (wsMinimized in TransCli.State) then
          TransCli.Activate();
      end;
    end;
    if Wm <> nil then
      Wm.DoOnClientRestored(Self);
  end;

  Include(FState, wsFocused);
  if Wm = nil then Exit;

  OldCli := Wm.FActiveClient;
  Wm.FActiveClient := Self;
  if Wm.Connection <> nil then
  begin
    if (OldCli <> nil) and (OldCli <> Self) then
      Exclude(OldCli.FState, wsFocused);

    if FIsReparented and (FFrameWindow <> 0) then
      WinToRaise := FFrameWindow
    else
      WinToRaise := FClientWindow;

    if FWindowType = wtDesktop then
      Vals1[0] := X11_STACK_BELOW
    else
      Vals1[0] := X11_STACK_ABOVE;
    X11ConfigureWindow(Wm.Connection, WinToRaise, X11_CONFIG_STACK_MODE, Vals1);

    if (FResizeWindow <> 0) and (WinToRaise = FFrameWindow) and not ((wsMaximizedHorz in FState) or (wsFullscreen in FState)) then
    begin
      Vals2[0] := WinToRaise;
      Vals2[1] := X11_STACK_BELOW;
      X11ConfigureWindow(Wm.Connection, FResizeWindow, X11_CONFIG_SIBLING or X11_CONFIG_STACK_MODE, Vals2);
    end;

    if Wm.Clients <> nil then
    begin
      for I := 0 to Wm.Clients.Count - 1 do
      begin
        TransCli := TX11WMClient(Wm.Clients[I]);
        if (TransCli <> Self) and (TransCli.TransientFor = FClientWindow) and
           not (wsMinimized in TransCli.State) and TransCli.IsReparented and (TransCli.FrameWindow <> 0) then
        begin
          Vals1[0] := X11_STACK_ABOVE;
          X11ConfigureWindow(Wm.Connection, TransCli.FrameWindow, X11_CONFIG_STACK_MODE, Vals1);
        end;
      end;
    end;

    X11SetInputFocus(Wm.Connection, FClientWindow, X11_INPUT_FOCUS_PTR_ROOT, X11_CURRENT_TIME);

    if FSupportsTakeFocus and (Wm.AtomWMTakeFocus <> 0) and (Wm.Ewmh <> nil) then
      X11SendClientMessage32(Wm.Connection, FClientWindow, FClientWindow, Wm.Ewmh.WM_PROTOCOLS,
                             X11_EVENT_MASK_NO_EVENT, 32, Wm.AtomWMTakeFocus, X11_CURRENT_TIME, 0, 0, 0);

    Wm.RefreshEWMHActiveWindow();
    Wm.Connection.Flush();
  end;

  Wm.DoOnClientActivated(Self);
end;

procedure TX11WMClient.Close();
var
  Wm: TX11WindowManager;
begin
  if not FCanClose then Exit;
  if FManager = nil then Exit;
  Wm := TX11WindowManager(FManager);
  if Wm.Connection = nil then Exit;

  if FSupportsDeleteWindow and (Wm.AtomWMDeleteWindow <> 0) and (Wm.Ewmh <> nil) then
  begin
    X11SendClientMessage32(Wm.Connection, FClientWindow, FClientWindow, Wm.Ewmh.WM_PROTOCOLS,
                           X11_EVENT_MASK_NO_EVENT, 32, Wm.AtomWMDeleteWindow, X11_CURRENT_TIME, 0, 0, 0);
    Wm.Connection.Flush();
  end
  else
  begin
    X11KillClient(Wm.Connection, FClientWindow);
    Wm.Connection.Flush();
  end;
end;

procedure TX11WMClient.Maximize();
var
  TargetRect, OldRect: TX11WMRect;
  TargetMon: TX11Monitor;
  Wm: TX11WindowManager;
begin
  if not FCanMaximize then Exit;
  OldRect := FCurrentRect;

  if FManager <> nil then
    TX11WindowManager(FManager).DoOnBeforeClientStateChange(Self);

  if not ((wsMaximizedHorz in FState) or (wsMaximizedVert in FState) or
          (wsTiledLeft in FState) or (wsTiledRight in FState) or
          (wsFullscreen in FState)) then
  begin
    if wsShaded in FState then
    begin
      FRestoredRect.X := FCurrentRect.X;
      FRestoredRect.Y := FCurrentRect.Y;
      FRestoredRect.Width := FCurrentRect.Width;
    end
    else
      FRestoredRect := FCurrentRect;
  end;

  Exclude(FState, wsTiledLeft);
  Exclude(FState, wsTiledRight);
  Include(FState, wsMaximizedHorz);
  Include(FState, wsMaximizedVert);
  if FManager <> nil then
  begin
    Wm := TX11WindowManager(FManager);
    TargetMon := CurrentMonitor();
    if (TargetMon <> nil) and (TargetMon.Workarea.Width > 0) and (TargetMon.Workarea.Height > 0) then
      TargetRect := TargetMon.Workarea
    else
      TargetRect := Wm.Workarea;

    if (TargetRect.Width <= 0) or (TargetRect.Height <= 0) then
    begin
      if Wm.HasScreen then
        TargetRect := TX11WMRect.Create(0, 0, Wm.ScreenWidth, Wm.ScreenHeight)
      else
        TargetRect := TX11WMRect.Create(0, 0, 1920, 1080);
    end;

    SetGeometry(TargetRect.X, TargetRect.Y, TargetRect.Width, TargetRect.Height);
    if (Wm.Connection <> nil) and (FResizeWindow <> 0) then
    begin
      X11UnmapWindow(Wm.Connection, FResizeWindow);
      Wm.Connection.Flush();
    end;
    Wm.DoOnClientMaximized(Self, OldRect);
  end;

  UpdateEWMHState();
end;

procedure TX11WMClient.TileLeft();
var
  TargetRect, OldRect: TX11WMRect;
  TargetMon: TX11Monitor;
  sw, sh: Int32;
begin
  if not FCanResize then Exit;
  if (wsTiledLeft in FState) then Exit;
  OldRect := FCurrentRect;

  if FManager <> nil then
    TX11WindowManager(FManager).DoOnBeforeClientStateChange(Self);

  // Only update FRestoredRect if not already tiled, maximized, or fullscreen
  if not ((wsMaximizedHorz in FState) or (wsMaximizedVert in FState) or
          (wsTiledLeft in FState) or (wsTiledRight in FState) or
          (wsFullscreen in FState)) then
  begin
    if wsShaded in FState then
    begin
      FRestoredRect.X := FCurrentRect.X;
      FRestoredRect.Y := FCurrentRect.Y;
      FRestoredRect.Width := FCurrentRect.Width;
    end
    else
      FRestoredRect := FCurrentRect;
  end;

  Exclude(FState, wsMaximizedHorz);
  Exclude(FState, wsMaximizedVert);
  Exclude(FState, wsFullscreen);
  Exclude(FState, wsTiledRight);
  Include(FState, wsTiledLeft);

  if FManager <> nil then
  begin
    TargetMon := CurrentMonitor();
    if (TargetMon <> nil) and (TargetMon.Workarea.Width > 0) and (TargetMon.Workarea.Height > 0) then
      TargetRect := TargetMon.Workarea
    else
      TargetRect := TX11WindowManager(FManager).Workarea;

    if (TargetRect.Width > 0) and (TargetRect.Height > 0) then
    begin
      sw := TargetRect.Width;
      sh := TargetRect.Height;
      SetGeometry(TargetRect.X, TargetRect.Y, sw div 2, sh);
      UpdateEWMHState();
      TX11WindowManager(FManager).DoOnClientTiled(Self, OldRect);
      Exit;
    end;

    if TX11WindowManager(FManager).HasScreen then
    begin
      sw := TX11WindowManager(FManager).ScreenWidth;
      sh := TX11WindowManager(FManager).ScreenHeight;
    end
    else
    begin
      sw := 1920;
      sh := 1080;
    end;
    SetGeometry(0, 0, sw div 2, sh);
    UpdateEWMHState();
    TX11WindowManager(FManager).DoOnClientTiled(Self, OldRect);
    Exit;
  end;

  UpdateEWMHState();
end;

procedure TX11WMClient.TileRight();
var
  TargetRect, OldRect: TX11WMRect;
  TargetMon: TX11Monitor;
  sw, sh: Int32;
begin
  if not FCanResize then Exit;
  if (wsTiledRight in FState) then Exit;
  OldRect := FCurrentRect;

  if FManager <> nil then
    TX11WindowManager(FManager).DoOnBeforeClientStateChange(Self);

  // Only update FRestoredRect if not already tiled, maximized, or fullscreen
  if not ((wsMaximizedHorz in FState) or (wsMaximizedVert in FState) or
          (wsTiledLeft in FState) or (wsTiledRight in FState) or
          (wsFullscreen in FState)) then
  begin
    if wsShaded in FState then
    begin
      FRestoredRect.X := FCurrentRect.X;
      FRestoredRect.Y := FCurrentRect.Y;
      FRestoredRect.Width := FCurrentRect.Width;
    end
    else
      FRestoredRect := FCurrentRect;
  end;

  Exclude(FState, wsMaximizedHorz);
  Exclude(FState, wsMaximizedVert);
  Exclude(FState, wsFullscreen);
  Exclude(FState, wsTiledLeft);
  Include(FState, wsTiledRight);

  if FManager <> nil then
  begin
    TargetMon := CurrentMonitor();
    if (TargetMon <> nil) and (TargetMon.Workarea.Width > 0) and (TargetMon.Workarea.Height > 0) then
      TargetRect := TargetMon.Workarea
    else
      TargetRect := TX11WindowManager(FManager).Workarea;

    if (TargetRect.Width > 0) and (TargetRect.Height > 0) then
    begin
      sw := TargetRect.Width;
      sh := TargetRect.Height;
      SetGeometry(TargetRect.X + (sw div 2), TargetRect.Y, sw - (sw div 2), sh);
      UpdateEWMHState();
      TX11WindowManager(FManager).DoOnClientTiled(Self, OldRect);
      Exit;
    end;

    if TX11WindowManager(FManager).HasScreen then
    begin
      sw := TX11WindowManager(FManager).ScreenWidth;
      sh := TX11WindowManager(FManager).ScreenHeight;
    end
    else
    begin
      sw := 1920;
      sh := 1080;
    end;
    SetGeometry(sw div 2, 0, sw - (sw div 2), sh);
    UpdateEWMHState();
    TX11WindowManager(FManager).DoOnClientTiled(Self, OldRect);
    Exit;
  end;

  UpdateEWMHState();
end;


procedure TX11WMClient.Restore();
var
  Vals: array[0..1] of UInt32;
  WasMinimized, WasMaximized, WasTiled: Boolean;
  OldRect: TX11WMRect;
  Wm: TX11WindowManager;
begin
  OldRect := FCurrentRect;
  WasMinimized := wsMinimized in FState;
  Wm := nil;
  if FManager <> nil then Wm := TX11WindowManager(FManager);

  if WasMinimized then
  begin
    Exclude(FState, wsMinimized);
    if (Wm <> nil) and (Wm.Connection <> nil) then
    begin
      if FIsReparented and (FFrameWindow <> 0) then
        X11MapWindow(Wm.Connection, FFrameWindow);
      X11MapWindow(Wm.Connection, FClientWindow);
      if (FResizeWindow <> 0) and not ((wsMaximizedHorz in FState) or (wsFullscreen in FState)) then
      begin
        X11MapWindow(Wm.Connection, FResizeWindow);
        if FFrameWindow <> 0 then
        begin
          Vals[0] := FFrameWindow;
          Vals[1] := X11_STACK_BELOW;
          X11ConfigureWindow(Wm.Connection, FResizeWindow, X11_CONFIG_SIBLING or X11_CONFIG_STACK_MODE, Vals);
        end;
      end;
    end;
    UpdateEWMHState();
    if Wm <> nil then
      Wm.DoOnClientRestored(Self);
  end;

  WasMaximized := (wsMaximizedHorz in FState) or (wsMaximizedVert in FState);
  WasTiled := (wsTiledLeft in FState) or (wsTiledRight in FState);

  if WasMaximized or (wsFullscreen in FState) or WasTiled then
  begin
    if Wm <> nil then
      Wm.DoOnBeforeClientStateChange(Self);

    Exclude(FState, wsMaximizedHorz);
    Exclude(FState, wsMaximizedVert);
    Exclude(FState, wsFullscreen);
    Exclude(FState, wsTiledLeft);
    Exclude(FState, wsTiledRight);

    if (FRestoredRect.Width > 0) and (FRestoredRect.Height > 0) then
    begin
      SetGeometry(FRestoredRect.X, FRestoredRect.Y, FRestoredRect.Width, FRestoredRect.Height);
      if Wm <> nil then
      begin
        if WasMaximized then
          Wm.DoOnClientRestoredFromMaximized(Self, OldRect)
        else if WasTiled then
          Wm.DoOnClientRestoredFromTiled(Self, OldRect);
      end;
    end;

    if (Wm <> nil) and (Wm.Connection <> nil) and (FResizeWindow <> 0) and not (wsShaded in FState) then
    begin
      X11MapWindow(Wm.Connection, FResizeWindow);
      if FFrameWindow <> 0 then
      begin
        Vals[0] := FFrameWindow;
        Vals[1] := X11_STACK_BELOW;
        X11ConfigureWindow(Wm.Connection, FResizeWindow, X11_CONFIG_SIBLING or X11_CONFIG_STACK_MODE, Vals);
      end;
      Wm.Connection.Flush();
    end;
    UpdateEWMHState();
  end
  else if WasMinimized and (Wm <> nil) and (Wm.Connection <> nil) and (FResizeWindow <> 0) then
  begin
    X11MapWindow(Wm.Connection, FResizeWindow);
    if FFrameWindow <> 0 then
    begin
      Vals[0] := FFrameWindow;
      Vals[1] := X11_STACK_BELOW;
      X11ConfigureWindow(Wm.Connection, FResizeWindow, X11_CONFIG_SIBLING or X11_CONFIG_STACK_MODE, Vals);
    end;
    Wm.Connection.Flush();
  end;
end;

procedure TX11WMClient.Minimize();
var
  I: Int32;
  OtherCli, TransCli: TX11WMClient;
  Wm: TX11WindowManager;
begin
  if not FCanMinimize then Exit;
  if wsMinimized in FState then Exit;

  Include(FState, wsMinimized);
  Exclude(FState, wsFocused);

  Wm := nil;
  if FManager <> nil then Wm := TX11WindowManager(FManager);

  if (Wm <> nil) and (Wm.Connection <> nil) then
  begin
    if FIsReparented and (FFrameWindow <> 0) then
      X11UnmapWindow(Wm.Connection, FFrameWindow);
    X11UnmapWindow(Wm.Connection, FClientWindow);
    if FResizeWindow <> 0 then
      X11UnmapWindow(Wm.Connection, FResizeWindow);
    Wm.Connection.Flush();
  end;

  UpdateEWMHState();

  if Wm <> nil then
  begin
    if Wm.Clients <> nil then
    begin
      for I := 0 to Wm.Clients.Count - 1 do
      begin
        TransCli := TX11WMClient(Wm.Clients[I]);
        if (TransCli <> Self) and (TransCli.TransientFor = FClientWindow) and
           not (wsMinimized in TransCli.State) then
          TransCli.Minimize();
      end;
    end;

    if Wm.ActiveClient = Self then
    begin
      Wm.ActiveClient := nil;
      for I := Wm.Clients.Count - 1 downto 0 do
      begin
        OtherCli := TX11WMClient(Wm.Clients[I]);
        if (OtherCli <> Self) and not (wsMinimized in OtherCli.State) and OtherCli.IsReparented then
        begin
          OtherCli.Activate();
          Break;
        end;
      end;
    end;
    Wm.DoOnClientMinimized(Self);
  end;
end;

procedure TX11WMClient.Unminimize();
begin
  if not (wsMinimized in FState) then Exit;
  Activate();
end;


procedure TX11WMClient.SetFullscreen(const AFullscreen: Boolean);
var
  TargetMon: TX11Monitor;
  X, Y, W, H: Int32;
  Wm: TX11WindowManager;
begin
  if AFullscreen and not FCanMaximize then Exit;
  if AFullscreen = (wsFullscreen in FState) then Exit;

  if AFullscreen then
  begin
    if not ((wsMaximizedHorz in FState) or (wsMaximizedVert in FState) or
            (wsTiledLeft in FState) or (wsTiledRight in FState) or
            (wsFullscreen in FState)) then
    begin
      if wsShaded in FState then
      begin
        FRestoredRect.X := FCurrentRect.X;
        FRestoredRect.Y := FCurrentRect.Y;
        FRestoredRect.Width := FCurrentRect.Width;
      end
      else
        FRestoredRect := FCurrentRect;
    end;

    Exclude(FState, wsShaded);
    Include(FState, wsFullscreen);
    if FManager <> nil then
    begin
      Wm := TX11WindowManager(FManager);
      TargetMon := CurrentMonitor();
      if TargetMon <> nil then
      begin
        X := TargetMon.Rect.X;
        Y := TargetMon.Rect.Y;
        W := TargetMon.Rect.Width;
        H := TargetMon.Rect.Height;
      end
      else if Wm.HasScreen then
      begin
        X := 0;
        Y := 0;
        W := Wm.ScreenWidth;
        H := Wm.ScreenHeight;
      end
      else
      begin
        X := 0;
        Y := 0;
        W := 1920;
        H := 1080;
      end;
      SetGeometry(X, Y, W, H);
      if (Wm.Connection <> nil) and (FResizeWindow <> 0) then
      begin
        X11UnmapWindow(Wm.Connection, FResizeWindow);
        Wm.Connection.Flush();
      end;
    end;
    UpdateEWMHState();
  end
  else
    Restore();
end;

procedure TX11WMClient.Move(const AX, AY: Int32);
begin
  SetGeometry(AX, AY, FCurrentRect.Width, FCurrentRect.Height);
end;

procedure TX11WMClient.Resize(const AWidth, AHeight: Int32);
begin
  SetGeometry(FCurrentRect.X, FCurrentRect.Y, AWidth, AHeight);
end;


procedure TX11WMClient.SetGeometry(const AX, AY, AWidth, AHeight: Int32);
var
  Wm: TX11WindowManager;
  Values: array[0..3] of UInt32;
  InnerRect: TX11WMRect;
  Margin: Int32;
  th: Int32;
begin
  Wm := nil;
  if FManager <> nil then Wm := TX11WindowManager(FManager);
  if Wm <> nil then
    th := Wm.FrameMetrics.TitlebarHeight
  else
    th := 24;

  if wsShaded in FState then
  begin
    if AHeight > th then
      FUnshadedHeight := AHeight;
    FCurrentRect.X := AX;
    FCurrentRect.Y := AY;
    FCurrentRect.Width := AWidth;
    FCurrentRect.Height := th;
  end
  else
  begin
    FCurrentRect.X := AX;
    FCurrentRect.Y := AY;
    FCurrentRect.Width := AWidth;
    FCurrentRect.Height := AHeight;
    FUnshadedHeight := AHeight;
  end;

  if not ((wsMaximizedHorz in FState) or (wsMaximizedVert in FState) or
          (wsFullscreen in FState) or (wsTiledLeft in FState) or (wsTiledRight in FState)) then
  begin
    if wsShaded in FState then
    begin
      FRestoredRect.X := FCurrentRect.X;
      FRestoredRect.Y := FCurrentRect.Y;
      FRestoredRect.Width := FCurrentRect.Width;
    end
    else
      FRestoredRect := FCurrentRect;
  end;

  if Wm = nil then Exit;

  if Wm.Connection <> nil then
  begin
    if FIsReparented and (FFrameWindow <> 0) then
    begin
      Values[0] := UInt32(AX);
      Values[1] := UInt32(AY);
      Values[2] := UInt32(Max(1, AWidth));
      Values[3] := UInt32(Max(1, FCurrentRect.Height));
      X11ConfigureWindow(Wm.Connection, FFrameWindow,
        X11_CONFIG_X or X11_CONFIG_Y or X11_CONFIG_WIDTH or X11_CONFIG_HEIGHT, Values);

      if wsShaded in FState then
      begin
        Values[0] := 0;
        Values[1] := UInt32(FCurrentRect.Height);
        Values[2] := UInt32(Max(1, AWidth));
        Values[3] := 1;
        X11ConfigureWindow(Wm.Connection, FClientWindow,
          X11_CONFIG_X or X11_CONFIG_Y or X11_CONFIG_WIDTH or X11_CONFIG_HEIGHT, Values);
      end
      else
      begin
        if FExtendedClientArea then
          InnerRect := TX11WMRect.Create(
            Wm.FrameMetrics.BorderWidth,
            Wm.FrameMetrics.BorderWidth,
            AWidth - (Wm.FrameMetrics.BorderWidth * 2),
            AHeight - (Wm.FrameMetrics.BorderWidth * 2)
          )
        else
          InnerRect := Wm.FrameMetrics.FrameToClientInnerRect(FCurrentRect);
        Values[0] := UInt32(InnerRect.X);
        Values[1] := UInt32(InnerRect.Y);
        Values[2] := UInt32(Max(1, InnerRect.Width));
        Values[3] := UInt32(Max(1, InnerRect.Height));
        X11ConfigureWindow(Wm.Connection, FClientWindow,
          X11_CONFIG_X or X11_CONFIG_Y or X11_CONFIG_WIDTH or X11_CONFIG_HEIGHT, Values);
      end;

      if FResizeWindow <> 0 then
      begin
        if (wsMaximizedHorz in FState) or (wsMaximizedVert in FState) or
           (wsFullscreen in FState) or (wsShaded in FState) then
        begin
          X11UnmapWindow(Wm.Connection, FResizeWindow);
        end
        else
        begin
          Margin := 8;
          Values[0] := UInt32(AX - Margin);
          Values[1] := UInt32(AY - Margin);
          Values[2] := UInt32(Max(1, AWidth + (Margin * 2)));
          Values[3] := UInt32(Max(1, AHeight + (Margin * 2)));
          X11ConfigureWindow(Wm.Connection, FResizeWindow,
            X11_CONFIG_X or X11_CONFIG_Y or X11_CONFIG_WIDTH or X11_CONFIG_HEIGHT, Values);
          Wm.SetInputShapeMargin(FResizeWindow, AX, AY, AWidth, AHeight, Margin);
        end;
      end;
    end
    else
    begin
      Values[0] := UInt32(AX);
      Values[1] := UInt32(AY);
      Values[2] := UInt32(Max(1, AWidth));
      Values[3] := UInt32(Max(1, AHeight));
      X11ConfigureWindow(Wm.Connection, FClientWindow,
        X11_CONFIG_X or X11_CONFIG_Y or X11_CONFIG_WIDTH or X11_CONFIG_HEIGHT, Values);
    end;

    Wm.Connection.Flush();
  end;

  Wm.DoOnClientConfigure(Self);
end;

procedure TX11WMClient.SetDesktop(const ADesktopIndex: Int32);
var
  Wm: TX11WindowManager;
  d: UInt32;
begin
  FDesktop := ADesktopIndex;
  if FManager = nil then Exit;
  Wm := TX11WindowManager(FManager);

  if (Wm.Connection <> nil) and Wm.EwmhInitialized and (Wm.Ewmh <> nil) and (FClientWindow <> 0) then
  begin
    d := UInt32(FDesktop);
    X11ChangeProperty(Wm.Connection, FClientWindow, Wm.Ewmh._NET_WM_DESKTOP, X11_ATOM_CARDINAL, 32, @d, 1);
  end;

  if ShouldBeVisibleOnDesktop(Wm.CurrentDesktop) then
  begin
    if (not (wsMinimized in FState)) and (Wm.Connection <> nil) then
    begin
      if FIsReparented and (FFrameWindow <> 0) then
        X11MapWindow(Wm.Connection, FFrameWindow);
      X11MapWindow(Wm.Connection, FClientWindow);
      if FResizeWindow <> 0 then
        X11MapWindow(Wm.Connection, FResizeWindow);
      Wm.Connection.Flush();
    end;
  end
  else
  begin
    if Wm.Connection <> nil then
    begin
      Inc(FIgnoreUnmap);
      if FIsReparented and (FFrameWindow <> 0) then
      begin
        Inc(FIgnoreUnmap);
        X11UnmapWindow(Wm.Connection, FFrameWindow);
      end;
      X11UnmapWindow(Wm.Connection, FClientWindow);
      if FResizeWindow <> 0 then
        X11UnmapWindow(Wm.Connection, FResizeWindow);
      Wm.Connection.Flush();
    end;
    if Wm.ActiveClient = Self then
      Wm.ActiveClient := nil;
  end;

  Wm.DoOnClientPropertiesChanged(Self);
end;

procedure TX11WMClient.SetSticky(const ASticky: Boolean);
begin
  if ASticky then
  begin
    Include(FState, wsSticky);
    FDesktop := Int32(X11_ALL_DESKTOPS);
  end
  else
  begin
    Exclude(FState, wsSticky);
    if FManager <> nil then
      FDesktop := TX11WindowManager(FManager).CurrentDesktop
    else
      FDesktop := 0;
  end;
end;

function TX11WMClient.ConstrainSize(const AWidth, AHeight: Int32): TX11WMPoint;
var
  W, H: Int32;
begin
  if not FCanResize then
  begin
    Result.X := FCurrentRect.Width;
    Result.Y := FCurrentRect.Height;
    Exit;
  end;

  W := AWidth;
  H := AHeight;

  // Min dimensions
  if (FMinSize.X > 0) and (W < FMinSize.X) then W := FMinSize.X;
  if (FMinSize.Y > 0) and (H < FMinSize.Y) then H := FMinSize.Y;

  // Max dimensions
  if (FMaxSize.X > 0) and (W > FMaxSize.X) then W := FMaxSize.X;
  if (FMaxSize.Y > 0) and (H > FMaxSize.Y) then H := FMaxSize.Y;

  // Increments
  if FSizeInc.X > 1 then
    W := FBaseSize.X + ((W - FBaseSize.X) div FSizeInc.X) * FSizeInc.X;
  if FSizeInc.Y > 1 then
    H := FBaseSize.Y + ((H - FBaseSize.Y) div FSizeInc.Y) * FSizeInc.Y;

  Result.X := W;
  Result.Y := H;
end;

function TX11WMClient.ShouldBeVisibleOnDesktop(const ACurrentDesktop: Int32): Boolean;
begin
  Result := (wsSticky in FState) or
            (FWindowType in [wtDock, wtDesktop]) or
            (UInt32(FDesktop) = X11_ALL_DESKTOPS) or
            (FDesktop = ACurrentDesktop);
end;

function TX11WMClient.TitlebarRect(): TX11WMRect;
begin
  Result := TX11WMRect.Create(0, 0, 0, 0);
  if not FIsReparented then Exit;
  if FManager = nil then Exit;

  Result.X := 0;
  Result.Y := 0;
  Result.Width := FCurrentRect.Width;
  Result.Height := TX11WindowManager(FManager).FrameMetrics.TitlebarHeight + TX11WindowManager(FManager).FrameMetrics.BorderWidth;
end;

function TX11WMClient.IsMenu(): Boolean;
begin
  Result := FWindowType in [wtMenu, wtDropdownMenu, wtPopupMenu, wtCombo];
end;

function TX11WMClient.IsDecorated(): Boolean;
begin
  Result := FIsReparented and not FBorderless and (FWindowType in [wtNormal, wtDialog]);
end;

function TX11WMClient.CurrentMonitor(): TX11Monitor;
begin
  if FManager <> nil then
    Result := TX11WindowManager(FManager).MonitorForClient(Self)
  else
    Result := nil;
end;

// ============================================================================
// TX11WindowManager
// ============================================================================


constructor TX11WindowManager.Create(AConn: TX11Connection = nil; const AScreenNum: Int32 = 0);
var
  ExtraAtoms: TX11UInt32Array;
  Conn: TX11Connection;
begin
  inherited Create();
  FConn := AConn;
  FScreenNum := AScreenNum;
  FScreenInfo.Root := 0;
  FScreenInfo.DefaultColormap := 0;
  FScreenInfo.WhitePixel := 0;
  FScreenInfo.BlackPixel := 0;
  FScreenInfo.WidthInPixels := 0;
  FScreenInfo.HeightInPixels := 0;
  FScreenInfo.WidthInMillim := 0;
  FScreenInfo.HeightInMillim := 0;
  FScreenInfo.RootVisual := 0;
  FScreenInfo.RootDepth := 0;
  SetLength(FScreenInfo.Depths, 0);
  FHasScreen := False;
  FScreenWidth := 1920;
  FScreenHeight := 1080;
  FRootWindow := 0;
  FEwmh := nil;
  FEwmhInitialized := False;
  FWMCheckWindow := 0;
  FWMName := 'FloriaWM';
  FFrameMetrics := TX11FrameMetrics.Create(24, 1);
  FClients := TObjectList.Create(True);
  FActiveClient := nil;
  FDesktopCount := 4;
  FCurrentDesktop := 0;
  FDesktopNames := TStringList.Create();
  FDesktopNames.Add('1');
  FDesktopNames.Add('2');
  FDesktopNames.Add('3');
  FDesktopNames.Add('4');
  FIsRunning := False;
  FShutdownRequested := False;
  FWakeupPipe[0] := -1;
  FWakeupPipe[1] := -1;
  FWakeupPipeValid := False;
  FTickIntervalMs := 16;
  FKeycodeTab := 0;
  FKeycodeSpace := 0;
  FKeycodeLeft := 0;
  FKeycodeRight := 0;
  FKeycodeUp := 0;
  FKeycodeDown := 0;
  FKeycodeEscape := 0;
  FKeycodeReturn := 0;
  FKeycodeAltL := 0;
  FKeycodeAltR := 0;
  FKeycodeD := 0;
  FKeycode1 := 0;
  FKeycode2 := 0;
  FKeycode3 := 0;
  FKeycode4 := 0;
  FModAlt := 0;
  FModSuper := 0;
  FModNumLock := 0;
  FModCapsLock := 0;
  FKeyBindingsValid := False;
  FSyncingFocus := False;
  FMruClients := TList<TX11WMClient>.Create();
  FWorkarea := TX11WMRect.Create(0, 0, 1920, 1080);
  FAtomWMDeleteWindow := 0;
  FAtomWMTakeFocus := 0;
  FAtomMotifWmHints := 0;
  FAtomNetWmStrut := 0;
  FAtomNetWmStrutPartial := 0;
  FAtomWMChangeState := 0;
  FAtomWMState := 0;
  FAtomNetWmExtendedClientArea := 0;
  FAtomNetWmStateExtendedClientArea := 0;
  FAtomNetWmWindowControlsInset := 0;
  FDragClient := nil;
  FDragMode := dmNone;
  FDragStartPointer := TX11WMPoint.Create(0, 0);
  FDragStartRect := TX11WMRect.Create(0, 0, 0, 0);
  FDragGrabFailureHook := nil;
  FOnFramePaint := nil;

  FCursorCtx := nil;
  FCursorNormal := 0;
  FCursorMove := 0;
  FCursorResizeLeft := 0;
  FCursorResizeRight := 0;
  FCursorResizeTop := 0;
  FCursorResizeBottom := 0;
  FCursorResizeTopLeft := 0;
  FCursorResizeTopRight := 0;
  FCursorResizeBottomLeft := 0;
  FCursorResizeBottomRight := 0;
  FCurrentRootCursor := 0;

  FMonitors := TObjectList.Create(True);
  FPrimaryMonitor := nil;
  FillByte(FRandRInfo, SizeOf(FRandRInfo), 0);
  FRandRAvailable := False;
  FRandREventBase := 0;
  FRandRErrorBase := 0;
  FillByte(FShapeInfo, SizeOf(FShapeInfo), 0);
  FRenderInfo.Available := False;
  FRenderInfo.MajorOpcode := 0;
  FRenderInfo.FirstEvent := 0;
  FRenderInfo.FirstError := 0;
  FRenderInfo.MajorVer := 0;
  FRenderInfo.MinorVer := 0;
  SetLength(FRenderInfo.Formats, 0);
  SetLength(FRenderInfo.Visuals, 0);
  FRenderInfo.Argb32Format := 0;
  FRenderInfo.Rgb24Format := 0;
  FRenderInfo.Alpha8Format := 0;
  FRenderInfo.Alpha1Format := 0;
  FillByte(FShmInfo, SizeOf(FShmInfo), 0);

  if (FConn <> nil) and FConn.Connected then
  begin
    Conn := FConn;
    if (FScreenNum >= 0) and (FScreenNum < Length(Conn.Setup.Screens)) then
      FScreenInfo := Conn.Setup.Screens[FScreenNum]
    else
      FScreenInfo := Conn.DefaultScreen;

    if FScreenInfo.Root <> 0 then
    begin
      FHasScreen := True;
      FRootWindow := FScreenInfo.Root;
      FScreenWidth := Int32(FScreenInfo.WidthInPixels);
      FScreenHeight := Int32(FScreenInfo.HeightInPixels);
      FWorkarea := TX11WMRect.Create(0, 0, FScreenWidth, FScreenHeight);
    end;

    ExtraAtoms := X11InternAtomsBatch(FConn, [
      'WM_DELETE_WINDOW',
      'WM_TAKE_FOCUS',
      '_MOTIF_WM_HINTS',
      '_NET_WM_STRUT',
      '_NET_WM_STRUT_PARTIAL',
      'WM_CHANGE_STATE',
      'WM_STATE',
      '_NET_WM_EXTENDED_CLIENT_AREA',
      '_NET_WM_STATE_EXTENDED_CLIENT_AREA',
      '_NET_WM_WINDOW_CONTROLS_INSET'
    ]);
    if Length(ExtraAtoms) >= 10 then
    begin
      FAtomWMDeleteWindow               := ExtraAtoms[0];
      FAtomWMTakeFocus                  := ExtraAtoms[1];
      FAtomMotifWmHints                 := ExtraAtoms[2];
      FAtomNetWmStrut                   := ExtraAtoms[3];
      FAtomNetWmStrutPartial            := ExtraAtoms[4];
      FAtomWMChangeState                := ExtraAtoms[5];
      FAtomWMState                      := ExtraAtoms[6];
      FAtomNetWmExtendedClientArea      := ExtraAtoms[7];
      FAtomNetWmStateExtendedClientArea := ExtraAtoms[8];
      FAtomNetWmWindowControlsInset     := ExtraAtoms[9];
    end;

    FShapeInfo := X11QueryShapeExtension(FConn);
    InitCursors();
  end;

  ResolveKeyBindings();
  RefreshMonitors();
end;

destructor TX11WindowManager.Destroy();
var
  I: Int32;
  Cli: TX11WMClient;
  DummyRevert: Byte;
begin
  if (FConn <> nil) and FConn.Connected and (FClients <> nil) then
  begin
    for I := 0 to FClients.Count - 1 do
    begin
      Cli := TX11WMClient(FClients[I]);
      if (Cli <> nil) and Cli.IsReparented then
      begin
        UnparentClient(Cli);
        if not (wsMinimized in Cli.State) then
          X11MapWindow(FConn, Cli.ClientWindow);
      end;
    end;

    FConn.Flush();
    X11GetInputFocusSync(FConn, DummyRevert);
  end;

  FCursorCtx := nil;
  FEwmh := nil;
  FMruClients := nil;
  FClients := nil;
  FDesktopNames := nil;
  FMonitors := nil;
  inherited Destroy();
end;

procedure TX11WindowManager.InitCursors();
begin
  if (FConn = nil) or (not FConn.Connected) then Exit;

  FRenderInfo := X11QueryRenderExtension(FConn);
  FCursorCtx := TX11CursorContext.Create(FConn, FRenderInfo);
  FCursorNormal := LoadCursor(['left_ptr', 'default']);
  FCursorMove := LoadCursor(['fleur', 'grabbing', 'move']);
  FCursorResizeLeft := LoadCursor(['left_side', 'sb_h_double_arrow', 'w-resize', 'ew-resize']);
  FCursorResizeRight := LoadCursor(['right_side', 'sb_h_double_arrow', 'e-resize', 'ew-resize']);
  FCursorResizeTop := LoadCursor(['top_side', 'sb_v_double_arrow', 'n-resize', 'ns-resize']);
  FCursorResizeBottom := LoadCursor(['bottom_side', 'sb_v_double_arrow', 's-resize', 'ns-resize']);
  FCursorResizeTopLeft := LoadCursor(['top_left_corner', 'nw-resize', 'nwse-resize']);
  FCursorResizeTopRight := LoadCursor(['top_right_corner', 'ne-resize', 'nesw-resize']);
  FCursorResizeBottomLeft := LoadCursor(['bottom_left_corner', 'sw-resize', 'nesw-resize']);
  FCursorResizeBottomRight := LoadCursor(['bottom_right_corner', 'se-resize', 'nwse-resize']);
end;

function TX11WindowManager.LoadCursor(const ANames: array of string): UInt32;
begin
  Result := 0;
  if FCursorCtx = nil then Exit;
  Result := FCursorCtx.LoadCursorAny(ANames);
end;

function TX11WindowManager.CursorForDragMode(const AMode: TX11DragMode): UInt32;
begin
  case AMode of
    dmMove: Result := FCursorMove;
    dmResizeLeft: Result := FCursorResizeLeft;
    dmResizeRight: Result := FCursorResizeRight;
    dmResizeTop: Result := FCursorResizeTop;
    dmResizeBottom: Result := FCursorResizeBottom;
    dmResizeTopLeft: Result := FCursorResizeTopLeft;
    dmResizeTopRight: Result := FCursorResizeTopRight;
    dmResizeBottomLeft: Result := FCursorResizeBottomLeft;
    dmResizeBottomRight: Result := FCursorResizeBottomRight;
    dmResize: Result := FCursorResizeBottomRight;
  else
    Result := FCursorNormal;
  end;
  if Result = 0 then
    Result := FCursorNormal;
end;

procedure TX11WindowManager.SetWindowCursor(const AWindow: UInt32; const ACursor: UInt32);
var
  Values: array[0..0] of UInt32;
begin
  if (FConn = nil) or (AWindow = 0) or (ACursor = 0) then Exit;
  Values[0] := ACursor;
  X11ChangeWindowAttributes(FConn, AWindow, X11_CW_CURSOR, Values);
  FConn.Flush();
end;

function TX11WindowManager.KeysymToKeycode(const AKeysym: UInt32): Byte;
var
  MinKc, MaxKc, Kc: Int32;
  PerKeycode, Col, Idx: Int32;
  PerKeycodeByte: Byte;
  Syms: TX11UInt32Array;
begin
  Result := 0;
  if (FConn = nil) or (not FConn.Connected) or (AKeysym = 0) then Exit;

  MinKc := Int32(FConn.Setup.MinKeyCode);
  MaxKc := Int32(FConn.Setup.MaxKeyCode);
  if MaxKc < MinKc then Exit;

  Syms := X11GetKeyboardMappingSync(FConn, Byte(MinKc), Byte(MaxKc - MinKc + 1), PerKeycodeByte);
  PerKeycode := Int32(PerKeycodeByte);
  if (PerKeycode <= 0) or (Length(Syms) = 0) then Exit;

  for Kc := MinKc to MaxKc do
  begin
    for Col := 0 to PerKeycode - 1 do
    begin
      Idx := (Kc - MinKc) * PerKeycode + Col;
      if (Idx >= 0) and (Idx < Length(Syms)) and (Syms[Idx] = AKeysym) then
      begin
        Result := Byte(Kc);
        Exit;
      end;
    end;
  end;
end;

function TX11WindowManager.KeycodeToModifierMask(const AKeycode: Byte): UInt16;
var
  PerModifier: Byte;
  Keycodes: TBytes;
  ModIdx, Slot, Idx: Int32;
begin
  Result := 0;
  if (FConn = nil) or (not FConn.Connected) or (AKeycode = 0) then Exit;

  Keycodes := X11GetModifierMappingSync(FConn, PerModifier);
  if (PerModifier = 0) or (Length(Keycodes) = 0) then Exit;

  for ModIdx := 0 to 7 do
  begin
    for Slot := 0 to Int32(PerModifier) - 1 do
    begin
      Idx := ModIdx * Int32(PerModifier) + Slot;
      if (Idx < Length(Keycodes)) and (Keycodes[Idx] = AKeycode) then
      begin
        Result := UInt16(1) shl ModIdx;
        Exit;
      end;
    end;
  end;
end;

procedure TX11WindowManager.ResolveKeyBindings();
var
  AltKc, SuperKc, NumKc, CapsKc: Byte;
begin
  FKeycodeTab := 0;
  FKeycodeSpace := 0;
  FKeycodeLeft := 0;
  FKeycodeRight := 0;
  FKeycodeUp := 0;
  FKeycodeDown := 0;
  FKeycodeEscape := 0;
  FKeycodeReturn := 0;
  FKeycodeAltL := 0;
  FKeycodeAltR := 0;
  FModAlt := 0;
  FModSuper := 0;
  FModNumLock := 0;
  FModCapsLock := 0;
  FKeyBindingsValid := False;

  if (FConn = nil) or (not FConn.Connected) then
  begin
    FKeycodeTab := 23;
    FKeycodeSpace := 65;
    FKeycodeLeft := 113;
    FKeycodeRight := 114;
    FKeycodeUp := 111;
    FKeycodeDown := 116;
    FKeycodeEscape := 9;
    FKeycodeReturn := 36;
    FKeycodeAltL := 64;
    FKeycodeAltR := 108;
    FKeycodeD := 40;
    FKeycode1 := 10;
    FKeycode2 := 11;
    FKeycode3 := 12;
    FKeycode4 := 13;
    FModAlt := X11_MOD_MASK_1;
    FModSuper := X11_MOD_MASK_4;
    FModNumLock := X11_MOD_MASK_2;
    FModCapsLock := X11_MOD_MASK_LOCK;
    FKeyBindingsValid := True;
    Exit;
  end;

  FKeycodeTab := KeysymToKeycode(XK_Tab);
  FKeycodeSpace := KeysymToKeycode(XK_space);
  FKeycodeLeft := KeysymToKeycode(XK_Left);
  FKeycodeRight := KeysymToKeycode(XK_Right);
  FKeycodeUp := KeysymToKeycode(XK_Up);
  FKeycodeDown := KeysymToKeycode(XK_Down);
  FKeycodeEscape := KeysymToKeycode(XK_Escape);
  FKeycodeReturn := KeysymToKeycode(XK_Return);
  FKeycodeAltL := KeysymToKeycode(XK_Alt_L);
  FKeycodeAltR := KeysymToKeycode(XK_Alt_R);
  FKeycodeD := KeysymToKeycode(XK_d_);
  FKeycode1 := KeysymToKeycode(XK_1);
  FKeycode2 := KeysymToKeycode(XK_2);
  FKeycode3 := KeysymToKeycode(XK_3);
  FKeycode4 := KeysymToKeycode(XK_4);

  AltKc := FKeycodeAltL;
  if AltKc = 0 then AltKc := FKeycodeAltR;
  FModAlt := KeycodeToModifierMask(AltKc);

  SuperKc := KeysymToKeycode(XK_Super_L);
  if SuperKc = 0 then SuperKc := KeysymToKeycode(XK_Super_R);
  FModSuper := KeycodeToModifierMask(SuperKc);

  NumKc := KeysymToKeycode(XK_Num_Lock);
  FModNumLock := KeycodeToModifierMask(NumKc);

  CapsKc := KeysymToKeycode(XK_Caps_Lock);
  FModCapsLock := KeycodeToModifierMask(CapsKc);

  if FModAlt = 0 then FModAlt := X11_MOD_MASK_1;
  if FModSuper = 0 then FModSuper := X11_MOD_MASK_4;
  if FModNumLock = 0 then FModNumLock := X11_MOD_MASK_2;

  FKeyBindingsValid := (FKeycodeTab <> 0);
end;

procedure TX11WindowManager.RebindGlobalKeys();
begin
  // Default: nothing to re-grab. Shells override.
end;

function TX11WindowManager.ClaimOwnership(): Boolean;
var
  Values: array[0..0] of UInt32;
  Err: TX11RawError;
begin
  Result := False;
  if (FConn = nil) or (not FConn.Connected) or (FRootWindow = 0) then Exit;

  Values[0] := X11_EVENT_MASK_SUBSTRUCTURE_REDIRECT or
               X11_EVENT_MASK_SUBSTRUCTURE_NOTIFY or
               X11_EVENT_MASK_STRUCTURE_NOTIFY or
               X11_EVENT_MASK_PROPERTY_CHANGE or
               X11_EVENT_MASK_BUTTON_PRESS or
               X11_EVENT_MASK_BUTTON_RELEASE or
               X11_EVENT_MASK_POINTER_MOTION or
               X11_EVENT_MASK_ENTER_WINDOW or
               X11_EVENT_MASK_LEAVE_WINDOW or
               X11_EVENT_MASK_FOCUS_CHANGE;

  if not X11ChangeWindowAttributesChecked(FConn, FRootWindow, X11_CW_EVENT_MASK, Values, Err) then
    Exit(False);

  if FCursorNormal <> 0 then
  begin
    SetWindowCursor(FRootWindow, FCursorNormal);
    FCurrentRootCursor := FCursorNormal;
  end;

  ResolveKeyBindings();

  FRandRInfo := X11QueryRandRExtension(FConn, 1, 5);
  FRandRAvailable := FRandRInfo.Available;
  FRandREventBase := FRandRInfo.FirstEvent;
  FRandRErrorBase := FRandRInfo.FirstError;
  if FRandRAvailable then
  begin
    X11RandRSelectInput(
      FConn,
      FRandRInfo,
      FRootWindow,
      X11_RANDR_NOTIFY_MASK_SCREEN_CHANGE or
      X11_RANDR_NOTIFY_MASK_CRTC_CHANGE or
      X11_RANDR_NOTIFY_MASK_OUTPUT_CHANGE
    );
  end;

  RefreshMonitors();
  Result := True;
end;

procedure TX11WindowManager.InitEWMH();
var
  SuppAtoms: array[0..56] of UInt32;
  EmptyVals: array of UInt32;
  TitleBytes: TBytes;
begin
  if (FConn = nil) or (not FConn.Connected) or (FRootWindow = 0) then Exit;

  if FEwmh = nil then
    FEwmh := TX11EwmhConnection.Create(FConn);
  FEwmhInitialized := (FEwmh._NET_SUPPORTED <> 0);
  if not FEwmhInitialized then Exit;

  SetLength(EmptyVals, 0);
  FWMCheckWindow := X11CreateWindowFull(
    FConn, 0, FRootWindow, -1, -1, 1, 1, 0,
    X11_WINDOW_CLASS_INPUT_ONLY, 0, 0, EmptyVals
  );

  FEwmh.SetSupportingWmCheck(FRootWindow, FWMCheckWindow);
  FEwmh.SetSupportingWmCheck(FWMCheckWindow, FWMCheckWindow);

  if Length(FWMName) > 0 then
    FEwmh.SetWmName(FWMCheckWindow, FWMName);

  SuppAtoms[0] := FEwmh._NET_SUPPORTED;
  SuppAtoms[1] := FEwmh._NET_SUPPORTING_WM_CHECK;
  SuppAtoms[2] := FEwmh._NET_WM_NAME;
  SuppAtoms[3] := FEwmh._NET_CLIENT_LIST;
  SuppAtoms[4] := FEwmh._NET_CLIENT_LIST_STACKING;
  SuppAtoms[5] := FEwmh._NET_ACTIVE_WINDOW;
  SuppAtoms[6] := FEwmh._NET_NUMBER_OF_DESKTOPS;
  SuppAtoms[7] := FEwmh._NET_CURRENT_DESKTOP;
  SuppAtoms[8] := FEwmh._NET_DESKTOP_NAMES;
  SuppAtoms[9] := FEwmh._NET_WORKAREA;
  SuppAtoms[10] := FEwmh._NET_WM_WINDOW_TYPE;
  SuppAtoms[11] := FEwmh._NET_WM_STATE;
  SuppAtoms[12] := FEwmh._NET_CLOSE_WINDOW;
  SuppAtoms[13] := FEwmh._NET_WM_MOVERESIZE;
  SuppAtoms[14] := FEwmh._NET_WM_PID;
  SuppAtoms[15] := FEwmh._NET_WM_DESKTOP;
  SuppAtoms[16] := FEwmh._NET_WM_STRUT;
  SuppAtoms[17] := FEwmh._NET_WM_STRUT_PARTIAL;
  SuppAtoms[18] := FEwmh._NET_WM_STATE_MAXIMIZED_HORZ;
  SuppAtoms[19] := FEwmh._NET_WM_STATE_MAXIMIZED_VERT;
  SuppAtoms[20] := FEwmh._NET_WM_STATE_FULLSCREEN;
  SuppAtoms[21] := FEwmh._NET_WM_STATE_HIDDEN;
  SuppAtoms[22] := FEwmh._NET_WM_STATE_ABOVE;
  SuppAtoms[23] := FEwmh._NET_SHOWING_DESKTOP;
  SuppAtoms[24] := FEwmh._NET_WM_WINDOW_TYPE_NORMAL;
  SuppAtoms[25] := FEwmh._NET_WM_WINDOW_TYPE_DIALOG;
  SuppAtoms[26] := FEwmh._NET_WM_WINDOW_TYPE_DOCK;
  SuppAtoms[27] := FEwmh._NET_WM_WINDOW_TYPE_DESKTOP;
  SuppAtoms[28] := FEwmh._NET_WM_WINDOW_TYPE_TOOLBAR;
  SuppAtoms[29] := FEwmh._NET_WM_WINDOW_TYPE_MENU;
  SuppAtoms[30] := FEwmh._NET_WM_WINDOW_TYPE_POPUP_MENU;
  SuppAtoms[31] := FEwmh._NET_WM_WINDOW_TYPE_DROPDOWN_MENU;
  SuppAtoms[32] := FEwmh._NET_WM_WINDOW_TYPE_TOOLTIP;
  SuppAtoms[33] := FEwmh._NET_WM_WINDOW_TYPE_NOTIFICATION;
  SuppAtoms[34] := FEwmh._NET_WM_WINDOW_TYPE_COMBO;
  SuppAtoms[35] := FEwmh._NET_WM_WINDOW_TYPE_UTILITY;
  SuppAtoms[36] := FEwmh._NET_WM_WINDOW_TYPE_SPLASH;
  SuppAtoms[37] := FEwmh._NET_MOVERESIZE_WINDOW;
  SuppAtoms[38] := FEwmh._NET_FRAME_EXTENTS;
  SuppAtoms[39] := FEwmh._NET_REQUEST_FRAME_EXTENTS;
  SuppAtoms[40] := FEwmh._NET_WM_ALLOWED_ACTIONS;
  SuppAtoms[41] := FEwmh._NET_WM_ACTION_MOVE;
  SuppAtoms[42] := FEwmh._NET_WM_ACTION_RESIZE;
  SuppAtoms[43] := FEwmh._NET_WM_ACTION_MINIMIZE;
  SuppAtoms[44] := FEwmh._NET_WM_ACTION_SHADE;
  SuppAtoms[45] := FEwmh._NET_WM_ACTION_STICK;
  SuppAtoms[46] := FEwmh._NET_WM_ACTION_MAXIMIZE_HORZ;
  SuppAtoms[47] := FEwmh._NET_WM_ACTION_MAXIMIZE_VERT;
  SuppAtoms[48] := FEwmh._NET_WM_ACTION_FULLSCREEN;
  SuppAtoms[49] := FEwmh._NET_WM_ACTION_CHANGE_DESKTOP;
  SuppAtoms[50] := FEwmh._NET_WM_ACTION_CLOSE;
  SuppAtoms[51] := FEwmh._NET_WM_ACTION_ABOVE;
  SuppAtoms[52] := FAtomNetWmExtendedClientArea;
  SuppAtoms[53] := FAtomNetWmStateExtendedClientArea;
  SuppAtoms[54] := FAtomNetWmWindowControlsInset;
  SuppAtoms[55] := FEwmh._NET_WM_STATE_SHADED;
  SuppAtoms[56] := FEwmh._NET_WM_ICON_GEOMETRY;

  FEwmh.SetSupported(FRootWindow, SuppAtoms);

  RefreshEWMHDesktop();
  RefreshEWMHClientList();
  FConn.Flush();
end;

procedure TX11WindowManager.UpdateAllowedActions(const AClient: TX11WMClient);
var
  Actions: array of UInt32;
  Count: Int32;
begin
  if (FConn = nil) or (AClient = nil) or (not FEwmhInitialized) or (FEwmh = nil) then Exit;

  SetLength(Actions, 12);
  Count := 0;
  Actions[Count] := FEwmh._NET_WM_ACTION_MOVE;
  Inc(Count);

  if AClient.CanResize then
  begin
    Actions[Count] := FEwmh._NET_WM_ACTION_RESIZE;
    Inc(Count);
  end;
  if AClient.CanMinimize then
  begin
    Actions[Count] := FEwmh._NET_WM_ACTION_MINIMIZE;
    Inc(Count);
  end;
  if AClient.CanMaximize then
  begin
    Actions[Count] := FEwmh._NET_WM_ACTION_MAXIMIZE_HORZ;
    Inc(Count);
    Actions[Count] := FEwmh._NET_WM_ACTION_MAXIMIZE_VERT;
    Inc(Count);
    Actions[Count] := FEwmh._NET_WM_ACTION_FULLSCREEN;
    Inc(Count);
  end;
  Actions[Count] := FEwmh._NET_WM_ACTION_CHANGE_DESKTOP;
  Inc(Count);
  Actions[Count] := FEwmh._NET_WM_ACTION_STICK;
  Inc(Count);
  Actions[Count] := FEwmh._NET_WM_ACTION_ABOVE;
  Inc(Count);
  if AClient.CanClose then
  begin
    Actions[Count] := FEwmh._NET_WM_ACTION_CLOSE;
    Inc(Count);
  end;

  SetLength(Actions, Count);
  FEwmh.SetWmAllowedActions(AClient.ClientWindow, Actions);
end;

procedure TX11WindowManager.RefreshEWMHClientList();
var
  WinList: array of UInt32;
  I, Count: Int32;
begin
  if (FConn = nil) or (not FEwmhInitialized) or (FEwmh = nil) then Exit;
  Count := FClients.Count;
  SetLength(WinList, Count);
  for I := 0 to Count - 1 do
    WinList[I] := TX11WMClient(FClients[I]).ClientWindow;
  FEwmh.SetClientList(FRootWindow, WinList);
end;

procedure TX11WindowManager.RefreshEWMHActiveWindow();
var
  Win: UInt32;
begin
  if (FConn = nil) or (not FEwmhInitialized) or (FEwmh = nil) then Exit;
  if FActiveClient <> nil then
    Win := FActiveClient.ClientWindow
  else
    Win := 0;
  FEwmh.SetActiveWindow(FRootWindow, Win);
end;

procedure TX11WindowManager.RefreshEWMHDesktop();
var
  Names: array of string;
  I: Int32;
begin
  if (FConn = nil) or (not FEwmhInitialized) or (FEwmh = nil) then Exit;
  FEwmh.SetNumberOfDesktops(FRootWindow, UInt32(FDesktopCount));
  FEwmh.SetCurrentDesktop(FRootWindow, UInt32(FCurrentDesktop));

  SetLength(Names, FDesktopNames.Count);
  for I := 0 to FDesktopNames.Count - 1 do
    Names[I] := FDesktopNames[I];
  if Length(Names) > 0 then
    FEwmh.SetDesktopNames(FRootWindow, Names);

  RefreshEWMHWorkarea();
end;

procedure TX11WindowManager.RefreshEWMHWorkarea();
var
  Areas: array of TX11EwmhWorkAreaRect;
  I: Int32;
begin
  if (FConn = nil) or (FRootWindow = 0) or (not FEwmhInitialized) or (FEwmh = nil) then Exit;
  if FDesktopCount <= 0 then Exit;

  SetLength(Areas, FDesktopCount);
  for I := 0 to FDesktopCount - 1 do
  begin
    Areas[I].X := UInt32(FWorkarea.X);
    Areas[I].Y := UInt32(FWorkarea.Y);
    Areas[I].Width := UInt32(Max(0, FWorkarea.Width));
    Areas[I].Height := UInt32(Max(0, FWorkarea.Height));
  end;
  FEwmh.SetWorkArea(FRootWindow, Areas);
  FConn.Flush();
end;

procedure TX11WindowManager.SetWorkarea(const AWorkarea: TX11WMRect);
begin
  FWorkarea := AWorkarea;
  if FPrimaryMonitor <> nil then
    FPrimaryMonitor.Workarea := AWorkarea;
end;

procedure TX11WindowManager.RecomputeWorkareas();
var
  ScreenWidth, ScreenHeight: Int32;
  NewWorkarea, OldWorkarea: TX11WMRect;
  Cli: TX11WMClient;
  Mon: TX11Monitor;
  I, M: Int32;
  AnyWorkareaChanged: Boolean;
  PrevMonWorkareas: array of TX11WMRect;
begin
  if FHasScreen then
  begin
    ScreenWidth := FScreenWidth;
    ScreenHeight := FScreenHeight;
  end
  else
  begin
    ScreenWidth := 1920;
    ScreenHeight := 1080;
  end;

  AnyWorkareaChanged := False;
  SetLength(PrevMonWorkareas, FMonitors.Count);

  // Reset workareas to full physical rects
  for M := 0 to FMonitors.Count - 1 do
  begin
    Mon := TX11Monitor(FMonitors[M]);
    PrevMonWorkareas[M] := Mon.Workarea;
    Mon.ResetWorkarea();
  end;

  // Apply all client struts against each monitor
  for I := 0 to FClients.Count - 1 do
  begin
    Cli := TX11WMClient(FClients[I]);
    if Cli.Strut.HasStrut() then
    begin
      for M := 0 to FMonitors.Count - 1 do
      begin
        Mon := TX11Monitor(FMonitors[M]);
        Mon.ApplyStrut(Cli.Strut, ScreenWidth, ScreenHeight);
      end;
    end;
  end;

  // Check if any monitor workarea changed
  for M := 0 to FMonitors.Count - 1 do
  begin
    Mon := TX11Monitor(FMonitors[M]);
    if (Mon.Workarea.X <> PrevMonWorkareas[M].X) or
       (Mon.Workarea.Y <> PrevMonWorkareas[M].Y) or
       (Mon.Workarea.Width <> PrevMonWorkareas[M].Width) or
       (Mon.Workarea.Height <> PrevMonWorkareas[M].Height) then
      AnyWorkareaChanged := True;
  end;

  // Keep FPrimaryMonitor consistent if Monitors was replaced externally
  if (FPrimaryMonitor <> nil) and (FMonitors.IndexOf(FPrimaryMonitor) < 0) then
    FPrimaryMonitor := nil;
  if (FPrimaryMonitor = nil) and (FMonitors.Count > 0) then
  begin
    for M := 0 to FMonitors.Count - 1 do
    begin
      Mon := TX11Monitor(FMonitors[M]);
      if Mon.IsPrimary then
      begin
        FPrimaryMonitor := Mon;
        Break;
      end;
    end;
    if FPrimaryMonitor = nil then
      FPrimaryMonitor := TX11Monitor(FMonitors[0]);
  end;

  // Global EWMH workarea corresponds to Primary monitor's workarea
  if FPrimaryMonitor <> nil then
    NewWorkarea := FPrimaryMonitor.Workarea
  else if FMonitors.Count > 0 then
    NewWorkarea := TX11Monitor(FMonitors[0]).Workarea
  else
    NewWorkarea := TX11WMRect.Create(0, 0, ScreenWidth, ScreenHeight);

  if (NewWorkarea.X <> FWorkarea.X) or
     (NewWorkarea.Y <> FWorkarea.Y) or
     (NewWorkarea.Width <> FWorkarea.Width) or
     (NewWorkarea.Height <> FWorkarea.Height) or
     AnyWorkareaChanged then
  begin
    OldWorkarea := FWorkarea;
    FWorkarea := NewWorkarea;
    RefreshEWMHWorkarea();
    DoOnWorkareaChanged(OldWorkarea, NewWorkarea);
  end;
end;

procedure TX11WindowManager.RecomputeWorkarea();
begin
  RecomputeWorkareas();
end;

procedure TX11WindowManager.DoOnWorkareaChanged(const AOldWorkarea, ANewWorkarea: TX11WMRect);
var
  I: Int32;
  Cli: TX11WMClient;
  TargetMon: TX11Monitor;
  MonWorkarea: TX11WMRect;
  HalfW: Int32;
begin
  for I := 0 to FClients.Count - 1 do
  begin
    Cli := TX11WMClient(FClients[I]);
    if (wsFullscreen in Cli.State) then
      Continue;

    TargetMon := MonitorForClient(Cli);
    if (TargetMon <> nil) and (TargetMon.Workarea.Width > 0) and (TargetMon.Workarea.Height > 0) then
      MonWorkarea := TargetMon.Workarea
    else
      MonWorkarea := ANewWorkarea;

    if (wsMaximizedHorz in Cli.State) and (wsMaximizedVert in Cli.State) then
    begin
      Cli.SetGeometry(MonWorkarea.X, MonWorkarea.Y, MonWorkarea.Width, MonWorkarea.Height);
    end
    else if (wsTiledLeft in Cli.State) then
    begin
      HalfW := MonWorkarea.Width div 2;
      Cli.SetGeometry(MonWorkarea.X, MonWorkarea.Y, HalfW, MonWorkarea.Height);
    end
    else if (wsTiledRight in Cli.State) then
    begin
      HalfW := MonWorkarea.Width div 2;
      Cli.SetGeometry(MonWorkarea.X + HalfW, MonWorkarea.Y, MonWorkarea.Width - HalfW, MonWorkarea.Height);
    end
    else
    begin
      // Floating window: ensure its titlebar is not covered by newly registered struts
      if (not (Cli.WindowType in [wtDesktop, wtDock, wtNotification, wtTooltip])) and
         (Cli.CurrentRect.Y < MonWorkarea.Y) then
      begin
        Cli.Move(Cli.CurrentRect.X, MonWorkarea.Y);
      end;
    end;
  end;
end;


function TX11WindowManager.RefreshMonitors(): Boolean;
var
  Mons: TX11MonitorGeometryArray;
  XinMons: TX11MonitorGeometryArray;
  Mon: TX11Monitor;
  MonName: string;
  Idx: Int32;
begin
  Result := False;
  FMonitors.Clear();
  FPrimaryMonitor := nil;

  if (FConn <> nil) and FConn.Connected and (FRootWindow <> 0) and FRandRAvailable then
  begin
    Mons := X11RandRGetMonitorsSync(FConn, FRandRInfo, FRootWindow, True, True);
    for Idx := 0 to High(Mons) do
    begin
      MonName := Mons[Idx].Name;
      if MonName = '' then
        MonName := 'Monitor-' + IntToStr(Idx + 1);
      Mon := TX11Monitor.Create(
        MonName,
        TX11WMRect.Create(Mons[Idx].X, Mons[Idx].Y, Mons[Idx].Width, Mons[Idx].Height),
        Mons[Idx].Primary,
        Idx
      );
      FMonitors.Add(Mon);
      if Mons[Idx].Primary and (FPrimaryMonitor = nil) then
        FPrimaryMonitor := Mon;
    end;
  end;

  if (FMonitors.Count <= 1) and (FConn <> nil) and FConn.Connected then
  begin
    XinMons := X11QueryXineramaScreensSync(FConn);
    if Length(XinMons) > 1 then
    begin
      FMonitors.Clear();
      FPrimaryMonitor := nil;
      for Idx := 0 to High(XinMons) do
      begin
        Mon := TX11Monitor.Create(
          'Head-' + IntToStr(Idx + 1),
          TX11WMRect.Create(XinMons[Idx].X, XinMons[Idx].Y, XinMons[Idx].Width, XinMons[Idx].Height),
          Idx = 0,
          Idx
        );
        FMonitors.Add(Mon);
        if (Idx = 0) and (FPrimaryMonitor = nil) then
          FPrimaryMonitor := Mon;
      end;
    end;
  end;

  if FMonitors.Count = 0 then
  begin
    if FHasScreen then
      Mon := TX11Monitor.Create('Default', TX11WMRect.Create(0, 0, FScreenWidth, FScreenHeight), True, 0)
    else
      Mon := TX11Monitor.Create('Default', TX11WMRect.Create(0, 0, 1920, 1080), True, 0);
    FMonitors.Add(Mon);
    FPrimaryMonitor := Mon;
  end
  else if FPrimaryMonitor = nil then
  begin
    FPrimaryMonitor := TX11Monitor(FMonitors[0]);
    FPrimaryMonitor.IsPrimary := True;
  end;

  RecomputeWorkareas();
  Result := True;
end;

function TX11WindowManager.GetMonitorCount(): Int32;
begin
  Result := FMonitors.Count;
end;

function TX11WindowManager.GetMonitor(const AIndex: Int32): TX11Monitor;
begin
  if (FMonitors <> nil) and (AIndex >= 0) and (AIndex < FMonitors.Count) then
    Result := TX11Monitor(FMonitors[AIndex])
  else
    Result := nil;
end;

function TX11WindowManager.MonitorForPoint(const AX, AY: Int32): TX11Monitor;
var
  I: Int32;
  Mon: TX11Monitor;
begin
  Result := nil;
  if FMonitors = nil then Exit;
  for I := 0 to FMonitors.Count - 1 do
  begin
    Mon := TX11Monitor(FMonitors[I]);
    if Mon.Contains(AX, AY) then
    begin
      Result := Mon;
      Exit;
    end;
  end;
  if FPrimaryMonitor <> nil then
    Result := FPrimaryMonitor
  else if FMonitors.Count > 0 then
    Result := TX11Monitor(FMonitors[0]);
end;

function TX11WindowManager.MonitorForRect(const ARect: TX11WMRect): TX11Monitor;
var
  I, MaxArea, Area: Int32;
  Mon, BestMon: TX11Monitor;
  CenterX, CenterY: Int32;
begin
  Result := nil;
  if (FMonitors = nil) or (FMonitors.Count = 0) then Exit;

  MaxArea := 0;
  BestMon := nil;

  for I := 0 to FMonitors.Count - 1 do
  begin
    Mon := TX11Monitor(FMonitors[I]);
    Area := Mon.IntersectionArea(ARect);
    if Area > MaxArea then
    begin
      MaxArea := Area;
      BestMon := Mon;
    end;
  end;

  if (BestMon <> nil) and (MaxArea > 0) then
  begin
    Result := BestMon;
    Exit;
  end;

  CenterX := ARect.X + (ARect.Width div 2);
  CenterY := ARect.Y + (ARect.Height div 2);
  Result := MonitorForPoint(CenterX, CenterY);
end;

function TX11WindowManager.MonitorForClient(const AClient: TX11WMClient): TX11Monitor;
begin
  Result := nil;
  if AClient = nil then Exit;
  Result := MonitorForRect(AClient.CurrentRect);
end;

function TX11WindowManager.AdjacentMonitor(const ACurrent: TX11Monitor; const ADirection: TX11Direction): TX11Monitor;
var
  I: Int32;
  Mon, BestMon: TX11Monitor;
  CurCenterX, CurCenterY: Int32;
  CandCenterX, CandCenterY: Int32;
  Dist, BestDist, DeltaPrimary, DeltaSecondary: Int32;
begin
  Result := ACurrent;
  if (FMonitors = nil) or (FMonitors.Count <= 1) or (ACurrent = nil) then Exit;

  CurCenterX := ACurrent.Rect.X + (ACurrent.Rect.Width div 2);
  CurCenterY := ACurrent.Rect.Y + (ACurrent.Rect.Height div 2);

  BestMon := nil;
  BestDist := High(Int32);

  for I := 0 to FMonitors.Count - 1 do
  begin
    Mon := TX11Monitor(FMonitors[I]);
    if Mon = ACurrent then Continue;

    CandCenterX := Mon.Rect.X + (Mon.Rect.Width div 2);
    CandCenterY := Mon.Rect.Y + (Mon.Rect.Height div 2);

    case ADirection of
      dirLeft:
      begin
        if CandCenterX < CurCenterX then
        begin
          DeltaPrimary := CurCenterX - CandCenterX;
          DeltaSecondary := Abs(CandCenterY - CurCenterY);
          Dist := DeltaPrimary + (DeltaSecondary * 2);
          if Dist < BestDist then
          begin
            BestDist := Dist;
            BestMon := Mon;
          end;
        end;
      end;
      dirRight:
      begin
        if CandCenterX > CurCenterX then
        begin
          DeltaPrimary := CandCenterX - CurCenterX;
          DeltaSecondary := Abs(CandCenterY - CurCenterY);
          Dist := DeltaPrimary + (DeltaSecondary * 2);
          if Dist < BestDist then
          begin
            BestDist := Dist;
            BestMon := Mon;
          end;
        end;
      end;
      dirUp:
      begin
        if CandCenterY < CurCenterY then
        begin
          DeltaPrimary := CurCenterY - CandCenterY;
          DeltaSecondary := Abs(CandCenterX - CurCenterX);
          Dist := DeltaPrimary + (DeltaSecondary * 2);
          if Dist < BestDist then
          begin
            BestDist := Dist;
            BestMon := Mon;
          end;
        end;
      end;
      dirDown:
      begin
        if CandCenterY > CurCenterY then
        begin
          DeltaPrimary := CandCenterY - CurCenterY;
          DeltaSecondary := Abs(CandCenterX - CurCenterX);
          Dist := DeltaPrimary + (DeltaSecondary * 2);
          if Dist < BestDist then
          begin
            BestDist := Dist;
            BestMon := Mon;
          end;
        end;
      end;
    end;
  end;

  if BestMon <> nil then
    Result := BestMon;
end;

procedure TX11WindowManager.MoveClientToMonitor(const AClient: TX11WMClient; const ATargetMonitor: TX11Monitor);
var
  SrcMon: TX11Monitor;
  RelX, RelY: Int32;
  NewX, NewY: Int32;
  HalfW: Int32;
begin
  if (AClient = nil) or (ATargetMonitor = nil) then Exit;

  if (wsMaximizedHorz in AClient.State) and (wsMaximizedVert in AClient.State) then
  begin
    AClient.SetGeometry(
      ATargetMonitor.Workarea.X,
      ATargetMonitor.Workarea.Y,
      ATargetMonitor.Workarea.Width,
      ATargetMonitor.Workarea.Height
    );
  end
  else if (wsTiledLeft in AClient.State) then
  begin
    HalfW := ATargetMonitor.Workarea.Width div 2;
    AClient.SetGeometry(
      ATargetMonitor.Workarea.X,
      ATargetMonitor.Workarea.Y,
      HalfW,
      ATargetMonitor.Workarea.Height
    );
  end
  else if (wsTiledRight in AClient.State) then
  begin
    HalfW := ATargetMonitor.Workarea.Width div 2;
    AClient.SetGeometry(
      ATargetMonitor.Workarea.X + HalfW,
      ATargetMonitor.Workarea.Y,
      ATargetMonitor.Workarea.Width - HalfW,
      ATargetMonitor.Workarea.Height
    );
  end
  else
  begin
    SrcMon := MonitorForClient(AClient);
    if SrcMon <> nil then
    begin
      RelX := AClient.CurrentRect.X - SrcMon.Rect.X;
      RelY := AClient.CurrentRect.Y - SrcMon.Rect.Y;
    end
    else
    begin
      RelX := 0;
      RelY := 0;
    end;

    NewX := ATargetMonitor.Rect.X + RelX;
    NewY := ATargetMonitor.Rect.Y + RelY;

    if NewX + AClient.CurrentRect.Width > ATargetMonitor.Rect.Right() then
      NewX := Max(ATargetMonitor.Rect.X, ATargetMonitor.Rect.Right() - AClient.CurrentRect.Width);
    if NewY + AClient.CurrentRect.Height > ATargetMonitor.Rect.Bottom() then
      NewY := Max(ATargetMonitor.Rect.Y, ATargetMonitor.Rect.Bottom() - AClient.CurrentRect.Height);
    if NewX < ATargetMonitor.Rect.X then NewX := ATargetMonitor.Rect.X;
    if NewY < ATargetMonitor.Rect.Y then NewY := ATargetMonitor.Rect.Y;

    AClient.Move(NewX, NewY);
    if not (wsShaded in AClient.State) then
      AClient.RestoredRect := AClient.CurrentRect
    else
    begin
      AClient.FRestoredRect.X := AClient.CurrentRect.X;
      AClient.FRestoredRect.Y := AClient.CurrentRect.Y;
    end;
  end;
end;

procedure TX11WindowManager.DoOnMonitorsChanged();
var
  I: Int32;
  Cli: TX11WMClient;
  Mon, TargetMon: TX11Monitor;
begin
  if (FMonitors = nil) or (FMonitors.Count = 0) then Exit;
  TargetMon := FPrimaryMonitor;
  if TargetMon = nil then
    TargetMon := TX11Monitor(FMonitors[0]);

  for I := 0 to FClients.Count - 1 do
  begin
    Cli := TX11WMClient(FClients[I]);
    Mon := MonitorForRect(Cli.CurrentRect);
    if (Mon = nil) or (Mon.IntersectionArea(Cli.CurrentRect) = 0) then
    begin
      MoveClientToMonitor(Cli, TargetMon);
    end
    else if (wsMaximizedHorz in Cli.State) and (wsMaximizedVert in Cli.State) then
    begin
      Cli.SetGeometry(Mon.Workarea.X, Mon.Workarea.Y, Mon.Workarea.Width, Mon.Workarea.Height);
    end
    else if (wsTiledLeft in Cli.State) then
    begin
      Cli.SetGeometry(Mon.Workarea.X, Mon.Workarea.Y, Mon.Workarea.Width div 2, Mon.Workarea.Height);
    end
    else if (wsTiledRight in Cli.State) then
    begin
      Cli.SetGeometry(Mon.Workarea.X + (Mon.Workarea.Width div 2), Mon.Workarea.Y, Mon.Workarea.Width - (Mon.Workarea.Width div 2), Mon.Workarea.Height);
    end;
  end;
end;


procedure TX11WindowManager.ReadClientProperties(const AClient: TX11WMClient);
var
  Attr: TX11WindowAttributes;
  Geom: TX11Geometry;
  WinTypes, States, Protos: TX11UInt32Array;
  WMClass: TX11WMClass;
  MwmHints: TX11MWMHints;
  SizeHints: TX11SizeHints;
  StrutPartial: TX11EwmhStrutPartial;
  Prop: TX11PropertyData;
  SLeft, SRight, STop, SBottom: UInt32;
  PidVal, DeskVal, TransFor: UInt32;
  IX, IY, IW, IH: Int32;
  I: Int32;
begin
  if (FConn = nil) or (AClient = nil) then Exit;

  AClient.CanResize := True;
  AClient.CanMaximize := True;
  AClient.CanMinimize := True;
  AClient.CanClose := True;
  AClient.HasMaximizeButton := True;
  AClient.HasMinimizeButton := True;
  AClient.HasCloseButton := True;

  if X11GetWindowAttributesSync(FConn, AClient.ClientWindow, Attr) then
    AClient.OverrideRedirect := Attr.OverrideRedirect;

  if not AClient.IsReparented then
  begin
    if X11GetGeometrySync(FConn, AClient.ClientWindow, Geom) then
      AClient.CurrentRect := TX11WMRect.Create(Geom.X, Geom.Y, Geom.Width, Geom.Height);
  end;

  if FEwmhInitialized and (FEwmh <> nil) then
  begin
    WinTypes := FEwmh.GetWmWindowTypeSync(AClient.ClientWindow);
    for I := 0 to High(WinTypes) do
    begin
      if WinTypes[I] = FEwmh._NET_WM_WINDOW_TYPE_DOCK then
      begin
        AClient.WindowType := wtDock;
        Break;
      end
      else if WinTypes[I] = FEwmh._NET_WM_WINDOW_TYPE_DESKTOP then
      begin
        AClient.WindowType := wtDesktop;
        Break;
      end
      else if WinTypes[I] = FEwmh._NET_WM_WINDOW_TYPE_SPLASH then
      begin
        AClient.WindowType := wtSplash;
        Break;
      end
      else if WinTypes[I] = FEwmh._NET_WM_WINDOW_TYPE_POPUP_MENU then
      begin
        AClient.WindowType := wtPopupMenu;
        Break;
      end
      else if WinTypes[I] = FEwmh._NET_WM_WINDOW_TYPE_DROPDOWN_MENU then
      begin
        AClient.WindowType := wtDropdownMenu;
        Break;
      end
      else if WinTypes[I] = FEwmh._NET_WM_WINDOW_TYPE_MENU then
      begin
        AClient.WindowType := wtMenu;
        Break;
      end
      else if WinTypes[I] = FEwmh._NET_WM_WINDOW_TYPE_COMBO then
      begin
        AClient.WindowType := wtCombo;
        Break;
      end
      else if WinTypes[I] = FEwmh._NET_WM_WINDOW_TYPE_TOOLTIP then
      begin
        AClient.WindowType := wtTooltip;
        Break;
      end
      else if WinTypes[I] = FEwmh._NET_WM_WINDOW_TYPE_NOTIFICATION then
      begin
        AClient.WindowType := wtNotification;
        Break;
      end
      else if WinTypes[I] = FEwmh._NET_WM_WINDOW_TYPE_DIALOG then
      begin
        AClient.WindowType := wtDialog;
        Break;
      end
      else if WinTypes[I] = FEwmh._NET_WM_WINDOW_TYPE_TOOLBAR then
      begin
        AClient.WindowType := wtToolbar;
        Break;
      end
      else if WinTypes[I] = FEwmh._NET_WM_WINDOW_TYPE_UTILITY then
      begin
        AClient.WindowType := wtUtility;
        Break;
      end
      else if WinTypes[I] = FEwmh._NET_WM_WINDOW_TYPE_DND then
      begin
        AClient.WindowType := wtDnd;
        Break;
      end
      else if WinTypes[I] = FEwmh._NET_WM_WINDOW_TYPE_NORMAL then
      begin
        AClient.WindowType := wtNormal;
        Break;
      end;
    end;
  end;

  if AClient.WindowType in [wtDialog, wtUtility, wtToolbar] then
  begin
    AClient.CanMaximize := False;
    AClient.HasMaximizeButton := False;
    AClient.CanMinimize := False;
    AClient.HasMinimizeButton := False;
  end
  else if AClient.WindowType in [wtDock, wtDesktop] then
  begin
    AClient.CanMaximize := False;
    AClient.HasMaximizeButton := False;
    AClient.CanMinimize := False;
    AClient.HasMinimizeButton := False;
    AClient.CanClose := False;
    AClient.HasCloseButton := False;
    AClient.CanResize := False;
  end;

  if FEwmhInitialized and (FEwmh <> nil) then
  begin
    if FEwmh.GetWmPidSync(AClient.ClientWindow, PidVal) then
      AClient.Pid := PidVal;

    AClient.FTitle := FEwmh.GetWmNameSync(AClient.ClientWindow);
    if AClient.FTitle = '' then
      AClient.FTitle := X11GetWMNameSync(FConn, AClient.ClientWindow);
  end;

  if X11GetWMClassSync(FConn, AClient.ClientWindow, WMClass) then
  begin
    AClient.WindowInstance := WMClass.InstanceName;
    AClient.WindowClass := WMClass.ClassName;
  end;

  if FEwmhInitialized and (FEwmh <> nil) then
  begin
    Protos := X11GetWMProtocolsSync(FConn, AClient.ClientWindow, FEwmh.WM_PROTOCOLS);
    for I := 0 to High(Protos) do
    begin
      if (FAtomWMDeleteWindow <> 0) and (Protos[I] = FAtomWMDeleteWindow) then
        AClient.SupportsDeleteWindow := True;
      if (FAtomWMTakeFocus <> 0) and (Protos[I] = FAtomWMTakeFocus) then
        AClient.SupportsTakeFocus := True;
    end;
  end;

  if (FAtomMotifWmHints <> 0) and X11GetMWMHintsSync(FConn, AClient.ClientWindow, FAtomMotifWmHints, MwmHints) then
  begin
    if (MwmHints.Flags and X11_MWM_HINTS_DECORATIONS) <> 0 then
    begin
      if MwmHints.Decorations = 0 then
        AClient.Borderless := True
      else
      begin
        AClient.Borderless := False;
        if (MwmHints.Decorations and X11_MWM_DECOR_ALL) <> 0 then
        begin
          if (MwmHints.Decorations and X11_MWM_DECOR_MINIMIZE) <> 0 then
            AClient.HasMinimizeButton := False;
          if (MwmHints.Decorations and X11_MWM_DECOR_MAXIMIZE) <> 0 then
            AClient.HasMaximizeButton := False;
          if (MwmHints.Decorations and (X11_MWM_DECOR_TITLE or X11_MWM_DECOR_MENU)) = (X11_MWM_DECOR_TITLE or X11_MWM_DECOR_MENU) then
            AClient.HasCloseButton := False;
        end
        else
        begin
          AClient.HasMinimizeButton := (MwmHints.Decorations and X11_MWM_DECOR_MINIMIZE) <> 0;
          AClient.HasMaximizeButton := (MwmHints.Decorations and X11_MWM_DECOR_MAXIMIZE) <> 0;
          AClient.HasCloseButton := (MwmHints.Decorations and (X11_MWM_DECOR_TITLE or X11_MWM_DECOR_MENU)) <> 0;
        end;
      end;
    end;

    if (MwmHints.Flags and X11_MWM_HINTS_FUNCTIONS) <> 0 then
    begin
      if (MwmHints.Functions and X11_MWM_FUNC_ALL) <> 0 then
      begin
        if (MwmHints.Functions and X11_MWM_FUNC_RESIZE) <> 0 then AClient.CanResize := False;
        if (MwmHints.Functions and X11_MWM_FUNC_MINIMIZE) <> 0 then AClient.CanMinimize := False;
        if (MwmHints.Functions and X11_MWM_FUNC_MAXIMIZE) <> 0 then AClient.CanMaximize := False;
        if (MwmHints.Functions and X11_MWM_FUNC_CLOSE) <> 0 then AClient.CanClose := False;
      end
      else
      begin
        AClient.CanResize := (MwmHints.Functions and X11_MWM_FUNC_RESIZE) <> 0;
        AClient.CanMinimize := (MwmHints.Functions and X11_MWM_FUNC_MINIMIZE) <> 0;
        AClient.CanMaximize := (MwmHints.Functions and X11_MWM_FUNC_MAXIMIZE) <> 0;
        AClient.CanClose := (MwmHints.Functions and X11_MWM_FUNC_CLOSE) <> 0;
      end;
    end;
  end;

  AClient.FStrut := TX11StrutPartial.Create();
  if FEwmhInitialized and (FEwmh <> nil) then
  begin
    if FEwmh.GetWmStrutPartialSync(AClient.ClientWindow, StrutPartial) then
    begin
      AClient.FStrut.Left := StrutPartial.Left;
      AClient.FStrut.Right := StrutPartial.Right;
      AClient.FStrut.Top := StrutPartial.Top;
      AClient.FStrut.Bottom := StrutPartial.Bottom;
      AClient.FStrut.LeftStartY := StrutPartial.LeftStartY;
      AClient.FStrut.LeftEndY := StrutPartial.LeftEndY;
      AClient.FStrut.RightStartY := StrutPartial.RightStartY;
      AClient.FStrut.RightEndY := StrutPartial.RightEndY;
      AClient.FStrut.TopStartX := StrutPartial.TopStartX;
      AClient.FStrut.TopEndX := StrutPartial.TopEndX;
      AClient.FStrut.BottomStartX := StrutPartial.BottomStartX;
      AClient.FStrut.BottomEndX := StrutPartial.BottomEndX;
    end
    else if FEwmh.GetWmStrutSync(AClient.ClientWindow, SLeft, SRight, STop, SBottom) then
    begin
      AClient.FStrut.Left := SLeft;
      AClient.FStrut.Right := SRight;
      AClient.FStrut.Top := STop;
      AClient.FStrut.Bottom := SBottom;
    end;

    States := FEwmh.GetWmStateSync(AClient.ClientWindow);
    for I := 0 to High(States) do
    begin
      if States[I] = FEwmh._NET_WM_STATE_MAXIMIZED_HORZ then Include(AClient.FState, wsMaximizedHorz)
      else if States[I] = FEwmh._NET_WM_STATE_MAXIMIZED_VERT then Include(AClient.FState, wsMaximizedVert)
      else if States[I] = FEwmh._NET_WM_STATE_FULLSCREEN then Include(AClient.FState, wsFullscreen)
      else if States[I] = FEwmh._NET_WM_STATE_HIDDEN then Include(AClient.FState, wsMinimized)
      else if States[I] = FEwmh._NET_WM_STATE_ABOVE then Include(AClient.FState, wsAbove)
      else if States[I] = FEwmh._NET_WM_STATE_BELOW then Include(AClient.FState, wsBelow)
      else if States[I] = FEwmh._NET_WM_STATE_STICKY then Include(AClient.FState, wsSticky)
      else if States[I] = FEwmh._NET_WM_STATE_SHADED then Include(AClient.FState, wsShaded)
      else if (FAtomNetWmStateExtendedClientArea <> 0) and (States[I] = FAtomNetWmStateExtendedClientArea) then
        AClient.ExtendedClientArea := True;
    end;

    if FEwmh.GetWmDesktopSync(AClient.ClientWindow, DeskVal) then
      AClient.FDesktop := Int32(DeskVal)
    else
    begin
      if (AClient.WindowType in [wtDock, wtDesktop]) or (wsSticky in AClient.State) then
        AClient.FDesktop := Int32($FFFFFFFF)
      else
        AClient.FDesktop := FCurrentDesktop;
      FEwmh.SetWmDesktop(AClient.ClientWindow, UInt32(AClient.FDesktop));
    end;

    if FEwmh.GetWmIconGeometrySync(AClient.ClientWindow, IX, IY, IW, IH) then
      AClient.FIconGeometry := TX11WMRect.Create(IX, IY, IW, IH)
    else
      AClient.FIconGeometry := TX11WMRect.Create(0, 0, 0, 0);
  end;

  if X11GetWMNormalHintsSync(FConn, AClient.ClientWindow, SizeHints) then
  begin
    if (SizeHints.Flags and X11_ICCCM_SIZE_HINT_US_POSITION) <> 0 then AClient.FHasUserPosition := True;
    if (SizeHints.Flags and X11_ICCCM_SIZE_HINT_P_POSITION) <> 0 then AClient.FHasProgramPosition := True;
    if (SizeHints.Flags and X11_ICCCM_SIZE_HINT_P_MIN_SIZE) <> 0 then
      AClient.FMinSize := TX11WMPoint.Create(SizeHints.MinWidth, SizeHints.MinHeight);
    if (SizeHints.Flags and X11_ICCCM_SIZE_HINT_P_MAX_SIZE) <> 0 then
      AClient.FMaxSize := TX11WMPoint.Create(SizeHints.MaxWidth, SizeHints.MaxHeight);
    if (SizeHints.Flags and X11_ICCCM_SIZE_HINT_BASE_SIZE) <> 0 then
      AClient.FBaseSize := TX11WMPoint.Create(SizeHints.BaseWidth, SizeHints.BaseHeight);
    if (SizeHints.Flags and X11_ICCCM_SIZE_HINT_P_RESIZE_INC) <> 0 then
      AClient.FSizeInc := TX11WMPoint.Create(Max(1, SizeHints.WidthInc), Max(1, SizeHints.HeightInc));
    if (SizeHints.Flags and X11_ICCCM_SIZE_HINT_P_WIN_GRAVITY) <> 0 then
      AClient.FWinGravity := SizeHints.WinGravity;
  end;

  if X11GetWMTransientForSync(FConn, AClient.ClientWindow, TransFor) then
    AClient.TransientFor := TransFor
  else
    AClient.TransientFor := 0;

  if (FAtomNetWmExtendedClientArea <> 0) and
     X11GetPropertySync(FConn, AClient.ClientWindow, FAtomNetWmExtendedClientArea, X11_ATOM_CARDINAL, Prop, False) and
     (Length(Prop.Data) >= 4) then
    AClient.ExtendedClientArea := ReadU32LE(Prop.Data, 0) <> 0;

  if (AClient.MinSize.X > 0) and (AClient.MaxSize.X > 0) and
     (AClient.MinSize.Y > 0) and (AClient.MaxSize.Y > 0) and
     (AClient.MinSize.X >= AClient.MaxSize.X) and
     (AClient.MinSize.Y >= AClient.MaxSize.Y) then
  begin
    AClient.CanResize := False;
    AClient.CanMaximize := False;
    AClient.HasMaximizeButton := False;
  end;

  if not AClient.CanResize then
  begin
    AClient.CanMaximize := False;
    AClient.HasMaximizeButton := False;
  end;
  if not AClient.CanMaximize then AClient.HasMaximizeButton := False;
  if not AClient.HasMaximizeButton then AClient.CanMaximize := False;
  if not AClient.CanMinimize then AClient.HasMinimizeButton := False;
  if not AClient.HasMinimizeButton then AClient.CanMinimize := False;
  if not AClient.CanClose then AClient.HasCloseButton := False;
  if not AClient.HasCloseButton then AClient.CanClose := False;

  if AClient.IsReparented then
  begin
    if not AClient.CanResize then
    begin
      if AClient.ResizeWindow <> 0 then
      begin
        X11DestroyWindow(FConn, AClient.ResizeWindow);
        AClient.ResizeWindow := 0;
      end;
    end
    else
    begin
      if AClient.ResizeWindow = 0 then
        AClient.ResizeWindow := CreateResizeWindow(AClient, AClient.CurrentRect);
    end;
  end;

  if FEwmhInitialized then
    UpdateAllowedActions(AClient);
end;

procedure TX11WindowManager.SetInputShapeMargin(AWindow: UInt32; AX, AY, AWidth, AHeight, AMargin: Int32);
var
  Rects: array[0..3] of TX11Rect;
begin
  if (FConn = nil) or (not FShapeInfo.Available) or (AWindow = 0) then Exit;
  Rects[0].X := 0; Rects[0].Y := 0;
  Rects[0].Width := UInt16(Max(1, AWidth + AMargin * 2));
  Rects[0].Height := UInt16(AMargin);

  Rects[1].X := 0; Rects[1].Y := Int16(AHeight + AMargin);
  Rects[1].Width := UInt16(Max(1, AWidth + AMargin * 2));
  Rects[1].Height := UInt16(AMargin);

  Rects[2].X := 0; Rects[2].Y := Int16(AMargin);
  Rects[2].Width := UInt16(AMargin);
  Rects[2].Height := UInt16(Max(1, AHeight));

  Rects[3].X := Int16(AWidth + AMargin); Rects[3].Y := Int16(AMargin);
  Rects[3].Width := UInt16(AMargin);
  Rects[3].Height := UInt16(Max(1, AHeight));

  X11ShapeRectangles(FConn, FShapeInfo, X11_SHAPE_SO_SET, X11_SHAPE_SK_INPUT,
                     X11_SHAPE_ORDER_UNSORTED, AWindow, 0, 0, Rects);
end;

function TX11WindowManager.CreateFrameWindow(const AClient: TX11WMClient; const ARect: TX11WMRect): UInt32;
var
  ValueMask: UInt32;
  Values3: array[0..2] of UInt32;
  Values4: array[0..3] of UInt32;
  EventMask: UInt32;
begin
  Result := 0;
  if (FConn = nil) or (not FConn.Connected) then Exit;

  EventMask := X11_EVENT_MASK_EXPOSURE or
               X11_EVENT_MASK_SUBSTRUCTURE_NOTIFY or
               X11_EVENT_MASK_SUBSTRUCTURE_REDIRECT or
               X11_EVENT_MASK_BUTTON_PRESS or
               X11_EVENT_MASK_BUTTON_RELEASE or
               X11_EVENT_MASK_POINTER_MOTION or
               X11_EVENT_MASK_ENTER_WINDOW or
               X11_EVENT_MASK_LEAVE_WINDOW;

  if FCursorNormal <> 0 then
  begin
    ValueMask := X11_CW_BACK_PIXEL or X11_CW_BORDER_PIXEL or X11_CW_EVENT_MASK or X11_CW_CURSOR;
    Values4[0] := $C0C0C0;
    Values4[1] := $404040;
    Values4[2] := EventMask;
    Values4[3] := FCursorNormal;
    Result := X11CreateWindowFull(
      FConn, 0, FRootWindow, Int16(ARect.X), Int16(ARect.Y),
      UInt16(Max(1, ARect.Width)), UInt16(Max(1, ARect.Height)), 0,
      X11_WINDOW_CLASS_INPUT_OUTPUT, 0, ValueMask, Values4);
  end
  else
  begin
    ValueMask := X11_CW_BACK_PIXEL or X11_CW_BORDER_PIXEL or X11_CW_EVENT_MASK;
    Values3[0] := $C0C0C0;
    Values3[1] := $404040;
    Values3[2] := EventMask;
    Result := X11CreateWindowFull(
      FConn, 0, FRootWindow, Int16(ARect.X), Int16(ARect.Y),
      UInt16(Max(1, ARect.Width)), UInt16(Max(1, ARect.Height)), 0,
      X11_WINDOW_CLASS_INPUT_OUTPUT, 0, ValueMask, Values3);
  end;
end;

function TX11WindowManager.CreateResizeWindow(const AClient: TX11WMClient; const ARect: TX11WMRect): UInt32;
var
  ValueMask: UInt32;
  Values2: array[0..1] of UInt32;
  Values3: array[0..2] of UInt32;
  EventMask: UInt32;
  Margin: Int32;
begin
  Result := 0;
  if (FConn = nil) or (not FConn.Connected) then Exit;

  Margin := 8;
  EventMask := X11_EVENT_MASK_BUTTON_PRESS or
               X11_EVENT_MASK_BUTTON_RELEASE or
               X11_EVENT_MASK_POINTER_MOTION or
               X11_EVENT_MASK_ENTER_WINDOW or
               X11_EVENT_MASK_LEAVE_WINDOW;

  if FCursorNormal <> 0 then
  begin
    ValueMask := X11_CW_OVERRIDE_REDIRECT or X11_CW_EVENT_MASK or X11_CW_CURSOR;
    Values3[0] := 1;
    Values3[1] := EventMask;
    Values3[2] := FCursorNormal;
    Result := X11CreateWindowFull(
      FConn, 0, FRootWindow, Int16(ARect.X - Margin), Int16(ARect.Y - Margin),
      UInt16(Max(1, ARect.Width + Margin * 2)), UInt16(Max(1, ARect.Height + Margin * 2)), 0,
      X11_WINDOW_CLASS_INPUT_ONLY, 0, ValueMask, Values3);
  end
  else
  begin
    ValueMask := X11_CW_OVERRIDE_REDIRECT or X11_CW_EVENT_MASK;
    Values2[0] := 1;
    Values2[1] := EventMask;
    Result := X11CreateWindowFull(
      FConn, 0, FRootWindow, Int16(ARect.X - Margin), Int16(ARect.Y - Margin),
      UInt16(Max(1, ARect.Width + Margin * 2)), UInt16(Max(1, ARect.Height + Margin * 2)), 0,
      X11_WINDOW_CLASS_INPUT_ONLY, 0, ValueMask, Values2);
  end;

  if Result <> 0 then
  begin
    SetInputShapeMargin(Result, ARect.X, ARect.Y, ARect.Width, ARect.Height, Margin);
    FConn.Flush();
  end;
end;

function TX11WindowManager.ConstrainFrameToWorkingDisplay(const AFrameRect: TX11WMRect; const AClient: TX11WMClient = nil): TX11WMRect;
var
  TargetMon: TX11Monitor;
  wa: TX11WMRect;
  ParentCli: TX11WMClient;
begin
  Result := AFrameRect;
  TargetMon := nil;

  if (AClient <> nil) and (AClient.TransientFor <> 0) then
  begin
    ParentCli := FindClientByClientWindow(AClient.TransientFor);
    if ParentCli = nil then
      ParentCli := FindClient(AClient.TransientFor);
    if (ParentCli <> nil) and (ParentCli.WindowType <> wtDock) then
      TargetMon := MonitorForClient(ParentCli);
  end;

  if TargetMon = nil then
    TargetMon := MonitorForRect(AFrameRect);
  if TargetMon = nil then
    TargetMon := MonitorForPoint(AFrameRect.X, AFrameRect.Y);
  if TargetMon = nil then
    TargetMon := FPrimaryMonitor;
  if (TargetMon = nil) and (FMonitors <> nil) and (FMonitors.Count > 0) then
    TargetMon := TX11Monitor(FMonitors[0]);

  if TargetMon <> nil then
  begin
    if (TargetMon.Workarea.Width > 0) and (TargetMon.Workarea.Height > 0) then
      wa := TargetMon.Workarea
    else
      wa := TargetMon.Rect;

    if (TargetMon.Rect.Width > 0) and (TargetMon.Rect.Height > 0) then
    begin
      if wa.X < TargetMon.Rect.X then wa.X := TargetMon.Rect.X;
      if wa.Y < TargetMon.Rect.Y then wa.Y := TargetMon.Rect.Y;
      if wa.Right() > TargetMon.Rect.Right() then
        wa.Width := TargetMon.Rect.Right() - wa.X;
      if wa.Bottom() > TargetMon.Rect.Bottom() then
        wa.Height := TargetMon.Rect.Bottom() - wa.Y;
    end;
  end
  else if (FWorkarea.Width > 0) and (FWorkarea.Height > 0) then
    wa := FWorkarea
  else if FHasScreen then
    wa := TX11WMRect.Create(0, 0, FScreenWidth, FScreenHeight)
  else
    wa := TX11WMRect.Create(0, 0, 1920, 1080);

  // 1. Clamp size so frame does not exceed working display dimensions
  if (wa.Width > 0) and (Result.Width > wa.Width) then
    Result.Width := wa.Width;
  if (wa.Height > 0) and (Result.Height > wa.Height) then
    Result.Height := wa.Height;

  // 2. Clamp right and bottom edges
  if Result.Right() > wa.Right() then
    Result.X := wa.Right() - Result.Width;
  if Result.Bottom() > wa.Bottom() then
    Result.Y := wa.Bottom() - Result.Height;

  // 3. Clamp left and top edges (ensures titlebar never goes above topbar/struts)
  if Result.X < wa.X then
    Result.X := wa.X;
  if Result.Y < wa.Y then
    Result.Y := wa.Y;
end;


procedure TX11WindowManager.ReparentClient(const AClient: TX11WMClient);
var
  FrameRect, ClientInnerRect: TX11WMRect;
  FrameWin: UInt32;
  Values: array[0..1] of UInt32;
  PtrQ: TX11PointerQuery;
  Attr: TX11WindowAttributes;
  TargetMon: TX11Monitor;
  PlaceX, PlaceY: Int32;
  ParentCli: TX11WMClient;
begin
  if (AClient = nil) or AClient.IsReparented or (FConn = nil) then Exit;

  if AClient.CurrentRect.Width <= 1 then
    AClient.CurrentRect := TX11WMRect.Create(AClient.CurrentRect.X, AClient.CurrentRect.Y, 600, AClient.CurrentRect.Height);
  if AClient.CurrentRect.Height <= 1 then
    AClient.CurrentRect := TX11WMRect.Create(AClient.CurrentRect.X, AClient.CurrentRect.Y, AClient.CurrentRect.Width, 400);

  if ((AClient.WindowType = wtDialog) or (AClient.TransientFor <> 0)) and
     not AClient.HasUserPosition and
     not (wsMaximizedHorz in AClient.State) and not (wsFullscreen in AClient.State) then
  begin
    ParentCli := nil;
    if AClient.TransientFor <> 0 then
    begin
      ParentCli := FindClientByClientWindow(AClient.TransientFor);
      if ParentCli = nil then ParentCli := FindClient(AClient.TransientFor);
      if (ParentCli <> nil) and (ParentCli.WindowType = wtDock) then ParentCli := nil;
    end;
    if (ParentCli = nil) and (FActiveClient <> nil) and (FActiveClient <> AClient) and
       (FActiveClient.WindowType in [wtNormal, wtDialog]) then
      ParentCli := FActiveClient;

    if ParentCli <> nil then
    begin
      TargetMon := MonitorForClient(ParentCli);
      if TargetMon = nil then TargetMon := FPrimaryMonitor;
      PlaceX := ParentCli.CurrentRect.X + ((ParentCli.CurrentRect.Width - AClient.CurrentRect.Width) div 2);
      PlaceY := ParentCli.CurrentRect.Y + ((ParentCli.CurrentRect.Height - AClient.CurrentRect.Height) div 2);
    end
    else
    begin
      TargetMon := FPrimaryMonitor;
      if TargetMon <> nil then
      begin
        PlaceX := TargetMon.Workarea.X + ((TargetMon.Workarea.Width - AClient.CurrentRect.Width) div 2);
        PlaceY := TargetMon.Workarea.Y + ((TargetMon.Workarea.Height - AClient.CurrentRect.Height) div 2);
      end
      else
      begin
        PlaceX := 100;
        PlaceY := 100;
      end;
    end;

    if TargetMon <> nil then
    begin
      if PlaceX + AClient.CurrentRect.Width > TargetMon.Workarea.Right() then
        PlaceX := Max(TargetMon.Workarea.X, TargetMon.Workarea.Right() - AClient.CurrentRect.Width);
      if PlaceY + AClient.CurrentRect.Height > TargetMon.Workarea.Bottom() then
        PlaceY := Max(TargetMon.Workarea.Y, TargetMon.Workarea.Bottom() - AClient.CurrentRect.Height);
      if PlaceX < TargetMon.Workarea.X then PlaceX := TargetMon.Workarea.X;
      if PlaceY < TargetMon.Workarea.Y then PlaceY := TargetMon.Workarea.Y;
    end;

    AClient.CurrentRect := TX11WMRect.Create(PlaceX, PlaceY, AClient.CurrentRect.Width, AClient.CurrentRect.Height);
  end
  else if (AClient.CurrentRect.X = 0) and (AClient.CurrentRect.Y = 0) and
          not AClient.HasUserPosition and
          not (wsMaximizedHorz in AClient.State) and not (wsFullscreen in AClient.State) then
  begin
    if X11QueryPointerSync(FConn, FRootWindow, PtrQ) then
    begin
      TargetMon := MonitorForPoint(PtrQ.RootX, PtrQ.RootY);
      if TargetMon = nil then TargetMon := FPrimaryMonitor;
      if TargetMon <> nil then
      begin
        PlaceX := PtrQ.RootX - 30;
        PlaceY := PtrQ.RootY - 20;
      end
      else
      begin
        PlaceX := PtrQ.RootX;
        PlaceY := PtrQ.RootY;
      end;
    end
    else
    begin
      TargetMon := FPrimaryMonitor;
      if TargetMon <> nil then
      begin
        PlaceX := TargetMon.Workarea.X + 50;
        PlaceY := TargetMon.Workarea.Y + 50;
      end
      else
      begin
        PlaceX := 50;
        PlaceY := 50;
      end;
    end;

    if TargetMon <> nil then
    begin
      if PlaceX + AClient.CurrentRect.Width > TargetMon.Workarea.Right() then
        PlaceX := Max(TargetMon.Workarea.X, TargetMon.Workarea.Right() - AClient.CurrentRect.Width);
      if PlaceY + AClient.CurrentRect.Height > TargetMon.Workarea.Bottom() then
        PlaceY := Max(TargetMon.Workarea.Y, TargetMon.Workarea.Bottom() - AClient.CurrentRect.Height);
      if PlaceX < TargetMon.Workarea.X then PlaceX := TargetMon.Workarea.X;
      if PlaceY < TargetMon.Workarea.Y then PlaceY := TargetMon.Workarea.Y;
    end;

    AClient.CurrentRect := TX11WMRect.Create(PlaceX, PlaceY, AClient.CurrentRect.Width, AClient.CurrentRect.Height);
  end;

  if AClient.ExtendedClientArea then
  begin
    FrameRect := TX11WMRect.Create(
      AClient.CurrentRect.X,
      AClient.CurrentRect.Y,
      AClient.CurrentRect.Width + (FFrameMetrics.BorderWidth * 2),
      AClient.CurrentRect.Height + (FFrameMetrics.BorderWidth * 2)
    );
  end
  else
    FrameRect := FFrameMetrics.ClientToFrameRect(AClient.CurrentRect);

  if not (wsFullscreen in AClient.State) then
    FrameRect := ConstrainFrameToWorkingDisplay(FrameRect, AClient);

  if AClient.ExtendedClientArea then
  begin
    ClientInnerRect := TX11WMRect.Create(
      FFrameMetrics.BorderWidth,
      FFrameMetrics.BorderWidth,
      FrameRect.Width - (FFrameMetrics.BorderWidth * 2),
      FrameRect.Height - (FFrameMetrics.BorderWidth * 2)
    );
  end
  else
    ClientInnerRect := FFrameMetrics.FrameToClientInnerRect(FrameRect);

  FrameWin := CreateFrameWindow(AClient, FrameRect);
  if FrameWin = 0 then Exit;

  AClient.FrameWindow := FrameWin;
  if AClient.CanResize then
    AClient.ResizeWindow := CreateResizeWindow(AClient, FrameRect)
  else
    AClient.ResizeWindow := 0;
  AClient.CurrentRect := FrameRect;
  AClient.IsReparented := True;

  if X11GetWindowAttributesSync(FConn, AClient.ClientWindow, Attr) and
     (Attr.MapState <> X11_MAP_STATE_UNMAPPED) then
    Inc(AClient.FIgnoreUnmap);

  X11ReparentWindow(FConn, AClient.ClientWindow, FrameWin, Int16(ClientInnerRect.X), Int16(ClientInnerRect.Y));

  Values[0] := UInt32(Max(1, ClientInnerRect.Width));
  Values[1] := UInt32(Max(1, ClientInnerRect.Height));
  X11ConfigureWindow(FConn, AClient.ClientWindow, X11_CONFIG_WIDTH or X11_CONFIG_HEIGHT, Values);

  X11GrabButton(FConn, AClient.ClientWindow, False, X11_EVENT_MASK_BUTTON_PRESS,
                X11_GRAB_MODE_SYNC, X11_GRAB_MODE_ASYNC, 0, 0, 1, UInt16(X11_MOD_MASK_ANY));

  X11MapWindow(FConn, FrameWin);
  X11MapWindow(FConn, AClient.ClientWindow);
  if AClient.ResizeWindow <> 0 then
  begin
    X11MapWindow(FConn, AClient.ResizeWindow);
    Values[0] := FrameWin;
    Values[1] := X11_STACK_BELOW;
    X11ConfigureWindow(FConn, AClient.ResizeWindow, X11_CONFIG_SIBLING or X11_CONFIG_STACK_MODE, Values);
  end;

  UpdateFrameExtents(AClient);
  FConn.Flush();
  SendSyntheticConfigureNotify(AClient);
end;

procedure TX11WindowManager.UpdateFrameExtents(const AClient: TX11WMClient);
begin
  if (FConn = nil) or (AClient = nil) or (AClient.ClientWindow = 0) or (not FEwmhInitialized) or (FEwmh = nil) then Exit;

  if AClient.ExtendedClientArea then
    FEwmh.SetFrameExtents(AClient.ClientWindow,
      UInt32(FFrameMetrics.BorderWidth), UInt32(FFrameMetrics.BorderWidth), 0, UInt32(FFrameMetrics.BorderWidth))
  else
    FEwmh.SetFrameExtents(AClient.ClientWindow,
      UInt32(FFrameMetrics.Insets.Left), UInt32(FFrameMetrics.Insets.Right),
      UInt32(FFrameMetrics.Insets.Top), UInt32(FFrameMetrics.Insets.Bottom));
  FConn.Flush();
end;

procedure TX11WindowManager.SendSyntheticConfigureNotify(const AClient: TX11WMClient);
var
  RawEv: array[0..31] of Byte;
  InnerRect: TX11WMRect;
  CX, CY: Int16;
  CW, CH: UInt16;
begin
  if (FConn = nil) or (AClient = nil) or (AClient.ClientWindow = 0) then Exit;

  FillByte(RawEv[0], 32, 0);
  if AClient.IsReparented then
  begin
    if AClient.ExtendedClientArea then
      InnerRect := TX11WMRect.Create(
        FFrameMetrics.BorderWidth,
        FFrameMetrics.BorderWidth,
        AClient.CurrentRect.Width - (FFrameMetrics.BorderWidth * 2),
        AClient.CurrentRect.Height - (FFrameMetrics.BorderWidth * 2)
      )
    else
      InnerRect := FFrameMetrics.FrameToClientInnerRect(AClient.CurrentRect);
    CX := Int16(AClient.CurrentRect.X + InnerRect.X);
    CY := Int16(AClient.CurrentRect.Y + InnerRect.Y);
    CW := UInt16(Max(1, InnerRect.Width));
    CH := UInt16(Max(1, InnerRect.Height));
  end
  else
  begin
    CX := Int16(AClient.CurrentRect.X);
    CY := Int16(AClient.CurrentRect.Y);
    CW := UInt16(Max(1, AClient.CurrentRect.Width));
    CH := UInt16(Max(1, AClient.CurrentRect.Height));
  end;

  RawEv[0] := X11_EV_CONFIGURE_NOTIFY;
  RawEv[4] := Byte(AClient.ClientWindow and $FF);
  RawEv[5] := Byte((AClient.ClientWindow shr 8) and $FF);
  RawEv[6] := Byte((AClient.ClientWindow shr 16) and $FF);
  RawEv[7] := Byte((AClient.ClientWindow shr 24) and $FF);
  RawEv[8] := RawEv[4];
  RawEv[9] := RawEv[5];
  RawEv[10] := RawEv[6];
  RawEv[11] := RawEv[7];
  // above_sibling = 0 (12..15)
  RawEv[16] := Byte(UInt16(CX) and $FF);
  RawEv[17] := Byte((UInt16(CX) shr 8) and $FF);
  RawEv[18] := Byte(UInt16(CY) and $FF);
  RawEv[19] := Byte((UInt16(CY) shr 8) and $FF);
  RawEv[20] := Byte(CW and $FF);
  RawEv[21] := Byte((CW shr 8) and $FF);
  RawEv[22] := Byte(CH and $FF);
  RawEv[23] := Byte((CH shr 8) and $FF);

  X11SendEvent32(FConn, AClient.ClientWindow, False, X11_EVENT_MASK_STRUCTURE_NOTIFY, @RawEv[0]);
  FConn.Flush();
end;

procedure TX11WindowManager.UnparentClient(const AClient: TX11WMClient);
var
  ClientRootRect: TX11WMRect;
begin
  if (AClient = nil) or (not AClient.IsReparented) or (FConn = nil) then Exit;

  ClientRootRect := FFrameMetrics.FrameToClientRootRect(AClient.CurrentRect);
  X11ReparentWindow(FConn, AClient.ClientWindow, FRootWindow, Int16(ClientRootRect.X), Int16(ClientRootRect.Y));

  if AClient.FrameWindow <> 0 then
  begin
    X11DestroyWindow(FConn, AClient.FrameWindow);
    AClient.FrameWindow := 0;
  end;

  if AClient.ResizeWindow <> 0 then
  begin
    X11DestroyWindow(FConn, AClient.ResizeWindow);
    AClient.ResizeWindow := 0;
  end;

  AClient.IsReparented := False;
  AClient.CurrentRect := ClientRootRect;
  FConn.Flush();
end;

function TX11WindowManager.ManageWindow(const AWindow: UInt32): TX11WMClient;
var
  Cli: TX11WMClient;
  AttrMask: array[0..0] of UInt32;
  StackVal: array[0..0] of UInt32;
begin
  Result := FindClient(AWindow);
  if Result <> nil then Exit;

  Cli := TX11WMClient.Create(AWindow, Self);
  try
    if FConn <> nil then
      ReadClientProperties(Cli);

    if Cli.OverrideRedirect then
    begin
      Cli := nil;
      Exit(nil);
    end;

    if (Cli.WindowType in [wtDock, wtDesktop, wtSplash, wtMenu, wtDropdownMenu, wtPopupMenu, wtTooltip, wtNotification, wtCombo, wtDnd]) or Cli.Borderless then
    begin
      Cli.IsReparented := False;
      if FConn <> nil then
      begin
        if FEwmhInitialized and (FEwmh <> nil) then
          FEwmh.SetFrameExtents(Cli.ClientWindow, 0, 0, 0, 0);
        X11MapWindow(FConn, Cli.ClientWindow);
        if Cli.WindowType = wtDesktop then
        begin
          StackVal[0] := X11_STACK_BELOW;
          X11ConfigureWindow(FConn, Cli.ClientWindow, X11_CONFIG_STACK_MODE, StackVal);
        end;
      end;
    end
    else
    begin
      if FConn <> nil then
        ReparentClient(Cli)
      else
      begin
        if Cli.ExtendedClientArea then
        begin
          Cli.CurrentRect := TX11WMRect.Create(
            Cli.CurrentRect.X,
            Cli.CurrentRect.Y,
            Cli.CurrentRect.Width + (FFrameMetrics.BorderWidth * 2),
            Cli.CurrentRect.Height + (FFrameMetrics.BorderWidth * 2)
          );
        end
        else
          Cli.CurrentRect := FFrameMetrics.ClientToFrameRect(Cli.CurrentRect);
        if not (wsFullscreen in Cli.State) then
          Cli.CurrentRect := ConstrainFrameToWorkingDisplay(Cli.CurrentRect, Cli);
        Cli.IsReparented := True;
      end;
    end;

    if (FConn <> nil) and not (Cli.WindowType in [wtDesktop, wtDock]) then
    begin
      AttrMask[0] := X11_EVENT_MASK_STRUCTURE_NOTIFY or X11_EVENT_MASK_PROPERTY_CHANGE or
                     X11_EVENT_MASK_FOCUS_CHANGE;
      X11ChangeWindowAttributes(FConn, Cli.ClientWindow, X11_CW_EVENT_MASK, AttrMask);

      if not Cli.IsReparented then
        X11GrabButton(FConn, Cli.ClientWindow, False, X11_EVENT_MASK_BUTTON_PRESS,
                      X11_GRAB_MODE_SYNC, X11_GRAB_MODE_ASYNC, 0, 0, 1, UInt16(X11_MOD_MASK_ANY));

      X11GrabButton(FConn, Cli.ClientWindow, False, X11_EVENT_MASK_BUTTON_PRESS,
                    X11_GRAB_MODE_SYNC, X11_GRAB_MODE_ASYNC, 0, 0, 1, FModAlt);
      X11GrabButton(FConn, Cli.ClientWindow, False, X11_EVENT_MASK_BUTTON_PRESS,
                    X11_GRAB_MODE_SYNC, X11_GRAB_MODE_ASYNC, 0, 0, 1, FModAlt or FModNumLock);
      X11GrabButton(FConn, Cli.ClientWindow, False, X11_EVENT_MASK_BUTTON_PRESS,
                    X11_GRAB_MODE_SYNC, X11_GRAB_MODE_ASYNC, 0, 0, 3, FModAlt);
      X11GrabButton(FConn, Cli.ClientWindow, False, X11_EVENT_MASK_BUTTON_PRESS,
                    X11_GRAB_MODE_SYNC, X11_GRAB_MODE_ASYNC, 0, 0, 3, FModAlt or FModNumLock);
    end
    else if FConn <> nil then
    begin
      AttrMask[0] := X11_EVENT_MASK_STRUCTURE_NOTIFY or X11_EVENT_MASK_PROPERTY_CHANGE or
                     X11_EVENT_MASK_FOCUS_CHANGE;
      X11ChangeWindowAttributes(FConn, Cli.ClientWindow, X11_CW_EVENT_MASK, AttrMask);
    end;

    Cli.RestoredRect := Cli.CurrentRect;
    FClients.Add(Cli);
    if Cli.Strut.HasStrut() then
      RecomputeWorkarea();

    if (wsMaximizedHorz in Cli.State) and (wsMaximizedVert in Cli.State) then
    begin
      if Cli.CanMaximize then
      begin
        Cli.Maximize();
        SendSyntheticConfigureNotify(Cli);
      end
      else
      begin
        Exclude(Cli.FState, wsMaximizedHorz);
        Exclude(Cli.FState, wsMaximizedVert);
      end;
    end
    else if wsFullscreen in Cli.State then
    begin
      Exclude(Cli.FState, wsFullscreen);
      if Cli.CanMaximize then
      begin
        Cli.SetFullscreen(True);
        SendSyntheticConfigureNotify(Cli);
      end;
    end;

    Cli.UpdateEWMHState();
    Result := Cli;

    RefreshEWMHClientList();
    if FConn <> nil then
      FConn.Flush();

    DoOnClientMapped(Cli);
  except
    Cli := nil;
    raise;
  end;
end;

procedure TX11WindowManager.UnmanageWindow(const AClient: TX11WMClient);
var
  Idx: Int32;
  HadStrut: Boolean;
  WmStateData: array[0..1] of UInt32;
begin
  if AClient = nil then Exit;

  HadStrut := AClient.Strut.HasStrut();

  if FConn <> nil then
  begin
    if FAtomWMState <> 0 then
    begin
      WmStateData[0] := X11_ICCCM_WM_STATE_WITHDRAWN;
      WmStateData[1] := 0;
      X11ChangeProperty(FConn, AClient.ClientWindow, FAtomWMState, FAtomWMState, 32, @WmStateData[0], 2);
    end;
  end;

  if FActiveClient = AClient then
    FActiveClient := nil;

  if FDragClient = AClient then
    EndDrag();

  DoOnClientUnmapped(AClient);
  RemoveFromMru(AClient);

  if AClient.IsReparented and (FConn <> nil) then
    UnparentClient(AClient);

  Idx := FClients.IndexOf(AClient);
  if Idx >= 0 then
    FClients.Delete(Idx);

  if HadStrut then
    RecomputeWorkarea();

  RefreshEWMHClientList();
  RefreshEWMHActiveWindow();
  if FConn <> nil then
    FConn.Flush();
end;

function TX11WindowManager.FindClient(const AWindow: UInt32): TX11WMClient;
var
  I: Int32;
  Cli: TX11WMClient;
begin
  Result := nil;
  if AWindow = 0 then Exit;
  for I := 0 to FClients.Count - 1 do
  begin
    Cli := TX11WMClient(FClients[I]);
    if (Cli.ClientWindow = AWindow) or (Cli.FrameWindow = AWindow) or (Cli.ResizeWindow = AWindow) or
       ((Cli.ControlsWindow <> 0) and (Cli.ControlsWindow = AWindow)) then
      Exit(Cli);
  end;
end;

function TX11WindowManager.FindClientByClientWindow(const AWindow: UInt32): TX11WMClient;
var
  I: Int32;
  Cli: TX11WMClient;
begin
  Result := nil;
  if AWindow = 0 then Exit;
  for I := 0 to FClients.Count - 1 do
  begin
    Cli := TX11WMClient(FClients[I]);
    if Cli.ClientWindow = AWindow then
      Exit(Cli);
  end;
end;

function TX11WindowManager.FindClientByFrameWindow(const AWindow: UInt32): TX11WMClient;
var
  I: Int32;
  Cli: TX11WMClient;
begin
  Result := nil;
  if AWindow = 0 then Exit;
  for I := 0 to FClients.Count - 1 do
  begin
    Cli := TX11WMClient(FClients[I]);
    if Cli.FrameWindow = AWindow then
      Exit(Cli);
  end;
end;

function TX11WindowManager.FindClientByResizeWindow(const AWindow: UInt32): TX11WMClient;
var
  I: Int32;
  Cli: TX11WMClient;
begin
  Result := nil;
  if AWindow = 0 then Exit;
  for I := 0 to FClients.Count - 1 do
  begin
    Cli := TX11WMClient(FClients[I]);
    if Cli.ResizeWindow = AWindow then
      Exit(Cli);
  end;
end;


procedure TX11WindowManager.ScanWindows();
var
  Tree: TX11QueryTreeResult;
  Attr: TX11WindowAttributes;
  ChildWin: UInt32;
  I: Int32;
  WmState, IconWin: UInt32;
  Cli: TX11WMClient;
begin
  if (FConn = nil) or (not FConn.Connected) or (FRootWindow = 0) then Exit;

  if not X11QueryTreeSync(FConn, FRootWindow, Tree) then Exit;

  for I := 0 to High(Tree.Children) do
  begin
    ChildWin := Tree.Children[I];
    if (ChildWin = FWMCheckWindow) or (ChildWin = FRootWindow) then Continue;

    if X11GetWindowAttributesSync(FConn, ChildWin, Attr) then
    begin
      if not Attr.OverrideRedirect then
      begin
        if Attr.MapState <> X11_MAP_STATE_UNMAPPED then
          ManageWindow(ChildWin)
        else if (FAtomWMState <> 0) and
                X11GetWMStateSync(FConn, ChildWin, FAtomWMState, WmState, IconWin) then
        begin
          if (WmState = X11_ICCCM_WM_STATE_NORMAL) or (WmState = X11_ICCCM_WM_STATE_ICONIC) then
            ManageWindow(ChildWin);
        end;
      end;
    end;
  end;

  RecomputeWorkarea();

  for I := FClients.Count - 1 downto 0 do
  begin
    Cli := TX11WMClient(FClients[I]);
    if (Cli <> nil) and (Cli.WindowType in [wtNormal, wtDialog]) and not (wsMinimized in Cli.State) then
    begin
      SetActiveClient(Cli);
      Break;
    end;
  end;
end;

function TX11WindowManager.ProcessRawEvent(const ARaw: TBytes): Boolean;
var
  Ev: TX11Event;
begin
  Result := False;
  if Length(ARaw) < 32 then Exit;

  if FRandRAvailable and X11IsRandREvent(FRandRInfo, ARaw[0]) then
  begin
    RefreshMonitors();
    DoOnMonitorsChanged();
    Result := True;
    Exit;
  end;

  Ev := X11DecodeEvent(FShmInfo, ARaw);
  Result := ProcessEvent(Ev);
end;

function TX11WindowManager.ProcessEvent(const AEvent: TX11Event): Boolean;
var
  Cli: TX11WMClient;
  FrameRect: TX11WMRect;
  CfgValues: array[0..6] of UInt32;
  newX, newY, newW, newH: Int32;
  valIdx: Int32;
  I: Int32;
  reqDragMode: TX11DragMode;
  Dir: UInt32;
  FrameExtentsData: array[0..3] of UInt32;
  isMaximizedOrTiled: Boolean;
  ShowDeskVal: UInt32;
begin
  Result := False;

  case AEvent.Kind of
    xekMapRequest:
    begin
      Cli := ManageWindow(AEvent.Window);
      if Cli <> nil then
        Cli.Activate();
      Result := True;
    end;

    xekConfigureRequest:
    begin
      Cli := FindClient(AEvent.Window);
      if Cli <> nil then
      begin
        isMaximizedOrTiled := (wsMaximizedHorz in Cli.State) or (wsMaximizedVert in Cli.State) or
                              (wsFullscreen in Cli.State) or (wsTiledLeft in Cli.State) or (wsTiledRight in Cli.State) or
                              (wsShaded in Cli.State);

        if (AEvent.Window = Cli.ClientWindow) and Cli.IsReparented then
        begin
          if Cli.ExtendedClientArea then
          begin
            newX := Cli.CurrentRect.X + FFrameMetrics.BorderWidth;
            newY := Cli.CurrentRect.Y + FFrameMetrics.BorderWidth;
            newW := Cli.CurrentRect.Width - (FFrameMetrics.BorderWidth * 2);
            newH := Cli.CurrentRect.Height - (FFrameMetrics.BorderWidth * 2);
          end
          else
          begin
            newX := Cli.CurrentRect.X + FFrameMetrics.Insets.Left;
            newY := Cli.CurrentRect.Y + FFrameMetrics.Insets.Top;
            newW := Cli.CurrentRect.Width - FFrameMetrics.Insets.Left - FFrameMetrics.Insets.Right;
            newH := Cli.CurrentRect.Height - FFrameMetrics.Insets.Top - FFrameMetrics.Insets.Bottom;
          end;

          if (AEvent.ValueMask and X11_CONFIG_X) <> 0 then newX := AEvent.X;
          if (AEvent.ValueMask and X11_CONFIG_Y) <> 0 then newY := AEvent.Y;
          if (AEvent.ValueMask and X11_CONFIG_WIDTH) <> 0 then newW := AEvent.Width;
          if (AEvent.ValueMask and X11_CONFIG_HEIGHT) <> 0 then newH := AEvent.Height;

          if Cli.ExtendedClientArea then
            FrameRect := TX11WMRect.Create(
              newX, newY,
              newW + (FFrameMetrics.BorderWidth * 2),
              newH + (FFrameMetrics.BorderWidth * 2)
            )
          else
            FrameRect := FFrameMetrics.ClientToFrameRect(TX11WMRect.Create(newX, newY, newW, newH));

          if not (wsFullscreen in Cli.State) then
            FrameRect := ConstrainFrameToWorkingDisplay(FrameRect, Cli);

          if isMaximizedOrTiled then
            SendSyntheticConfigureNotify(Cli)
          else
          begin
            Cli.SetGeometry(FrameRect.X, FrameRect.Y, FrameRect.Width, FrameRect.Height);
            SendSyntheticConfigureNotify(Cli);
          end;
        end
        else
        begin
          newX := Cli.CurrentRect.X;
          newY := Cli.CurrentRect.Y;
          newW := Cli.CurrentRect.Width;
          newH := Cli.CurrentRect.Height;

          if (AEvent.ValueMask and X11_CONFIG_X) <> 0 then newX := AEvent.X;
          if (AEvent.ValueMask and X11_CONFIG_Y) <> 0 then newY := AEvent.Y;
          if (AEvent.ValueMask and X11_CONFIG_WIDTH) <> 0 then newW := AEvent.Width;
          if (AEvent.ValueMask and X11_CONFIG_HEIGHT) <> 0 then newH := AEvent.Height;

          if isMaximizedOrTiled then
            SendSyntheticConfigureNotify(Cli)
          else
          begin
            Cli.SetGeometry(newX, newY, newW, newH);
            SendSyntheticConfigureNotify(Cli);
          end;
        end;

        if (AEvent.ValueMask and X11_CONFIG_STACK_MODE) <> 0 then
        begin
          if AEvent.Detail = X11_STACK_ABOVE then
            Cli.Activate();
        end;
      end
      else
      begin
        if FConn <> nil then
        begin
          valIdx := 0;
          if (AEvent.ValueMask and X11_CONFIG_X) <> 0 then
          begin
            CfgValues[valIdx] := UInt32(AEvent.X);
            Inc(valIdx);
          end;
          if (AEvent.ValueMask and X11_CONFIG_Y) <> 0 then
          begin
            CfgValues[valIdx] := UInt32(AEvent.Y);
            Inc(valIdx);
          end;
          if (AEvent.ValueMask and X11_CONFIG_WIDTH) <> 0 then
          begin
            CfgValues[valIdx] := UInt32(AEvent.Width);
            Inc(valIdx);
          end;
          if (AEvent.ValueMask and X11_CONFIG_HEIGHT) <> 0 then
          begin
            CfgValues[valIdx] := UInt32(AEvent.Height);
            Inc(valIdx);
          end;
          if (AEvent.ValueMask and X11_CONFIG_BORDER_WIDTH) <> 0 then
          begin
            CfgValues[valIdx] := UInt32(AEvent.BorderWidth);
            Inc(valIdx);
          end;
          if (AEvent.ValueMask and X11_CONFIG_SIBLING) <> 0 then
          begin
            CfgValues[valIdx] := AEvent.Child;
            Inc(valIdx);
          end;
          if (AEvent.ValueMask and X11_CONFIG_STACK_MODE) <> 0 then
          begin
            CfgValues[valIdx] := UInt32(AEvent.Detail);
            Inc(valIdx);
          end;

          if valIdx > 0 then
          begin
            case valIdx of
              1: X11ConfigureWindow(FConn, AEvent.Window, AEvent.ValueMask, [CfgValues[0]]);
              2: X11ConfigureWindow(FConn, AEvent.Window, AEvent.ValueMask, [CfgValues[0], CfgValues[1]]);
              3: X11ConfigureWindow(FConn, AEvent.Window, AEvent.ValueMask, [CfgValues[0], CfgValues[1], CfgValues[2]]);
              4: X11ConfigureWindow(FConn, AEvent.Window, AEvent.ValueMask, [CfgValues[0], CfgValues[1], CfgValues[2], CfgValues[3]]);
              5: X11ConfigureWindow(FConn, AEvent.Window, AEvent.ValueMask, [CfgValues[0], CfgValues[1], CfgValues[2], CfgValues[3], CfgValues[4]]);
              6: X11ConfigureWindow(FConn, AEvent.Window, AEvent.ValueMask, [CfgValues[0], CfgValues[1], CfgValues[2], CfgValues[3], CfgValues[4], CfgValues[5]]);
            else
              X11ConfigureWindow(FConn, AEvent.Window, AEvent.ValueMask, CfgValues);
            end;
          end;
          FConn.Flush();
        end;
      end;
      Result := True;
    end;

    xekUnmapNotify:
    begin
      Cli := FindClientByClientWindow(AEvent.Window);
      if Cli <> nil then
      begin
        if Cli.IsReparented and (AEvent.Parent = FRootWindow) then
          Exit(True);

        if Cli.IgnoreUnmap > 0 then
        begin
          Dec(Cli.FIgnoreUnmap);
          Exit(True);
        end;

        if (not (wsMinimized in Cli.State)) and Cli.ShouldBeVisibleOnDesktop(FCurrentDesktop) then
          UnmanageWindow(Cli);
      end;
      Result := True;
    end;

    xekDestroyNotify:
    begin
      Cli := FindClientByClientWindow(AEvent.Window);
      if Cli <> nil then
        UnmanageWindow(Cli);
      Result := True;
    end;

    xekButtonPress:
    begin
      Cli := FindClient(AEvent.Window);
      if Cli <> nil then
      begin
        Cli.Activate();
        if FConn <> nil then
        begin
          if AEvent.Window = Cli.ClientWindow then
            X11AllowEvents(FConn, X11_ALLOW_REPLAY_POINTER, AEvent.Time)
          else
            X11AllowEvents(FConn, X11_ALLOW_ASYNC_POINTER, AEvent.Time);
        end;

        if AEvent.Window = Cli.FrameWindow then
        begin
          if AEvent.Detail = 1 then
            BeginDrag(Cli, dmMove, AEvent.RootX, AEvent.RootY)
          else if AEvent.Detail = 3 then
            BeginDrag(Cli, dmResize, AEvent.RootX, AEvent.RootY);
        end;
      end;
      Result := True;
    end;

    xekButtonRelease:
    begin
      if FDragMode <> dmNone then
        EndDrag();
      Result := True;
    end;

    xekMotionNotify:
    begin
      if FDragMode <> dmNone then
        UpdateDrag(AEvent.RootX, AEvent.RootY);
      Result := True;
    end;

    xekMappingNotify:
    begin
      ResolveKeyBindings();
      RebindGlobalKeys();
      Result := True;
    end;

    xekFocusIn:
    begin
      if not FSyncingFocus then
      begin
        if (AEvent.Mode <> X11_NOTIFY_MODE_GRAB) and
           (AEvent.Mode <> X11_NOTIFY_MODE_UNGRAB) and
           (AEvent.Detail <> X11_NOTIFY_DETAIL_POINTER_ROOT) and
           (AEvent.Detail <> X11_NOTIFY_DETAIL_NONE) then
        begin
          Cli := FindClientByClientWindow(AEvent.Window);
          if Cli = nil then
            Cli := FindClient(AEvent.Window);
          if Cli <> nil then
            SyncActiveClientFromFocus(Cli);
        end;
      end;
      Result := True;
    end;

    xekFocusOut:
    begin
      Result := True;
    end;

    xekExpose:
    begin
      Cli := FindClientByFrameWindow(AEvent.Window);
      if (Cli <> nil) and (AEvent.Count = 0) then
        DoOnFramePaint(Cli, Cli.CurrentRect);
      Result := True;
    end;

    xekClientMessage:
    begin
      if FEwmhInitialized and (FEwmh <> nil) then
      begin
        if AEvent.MessageType = FEwmh._NET_CURRENT_DESKTOP then
          SwitchDesktop(Int32(AEvent.Data32[0]))
        else if AEvent.MessageType = FEwmh._NET_WM_DESKTOP then
        begin
          Cli := FindClientByClientWindow(AEvent.Window);
          if Cli <> nil then
            Cli.Desktop := Int32(AEvent.Data32[0]);
        end
        else if AEvent.MessageType = FEwmh._NET_ACTIVE_WINDOW then
        begin
          Cli := FindClientByClientWindow(AEvent.Window);
          if Cli <> nil then Cli.Activate();
        end
        else if AEvent.MessageType = FEwmh._NET_CLOSE_WINDOW then
        begin
          Cli := FindClientByClientWindow(AEvent.Window);
          if Cli <> nil then Cli.Close();
        end
        else if AEvent.MessageType = FEwmh._NET_WM_STATE then
        begin
          Cli := FindClientByClientWindow(AEvent.Window);
          if Cli <> nil then
          begin
            if (AEvent.Data32[1] = FEwmh._NET_WM_STATE_MAXIMIZED_HORZ) or
               (AEvent.Data32[1] = FEwmh._NET_WM_STATE_MAXIMIZED_VERT) or
               (AEvent.Data32[2] = FEwmh._NET_WM_STATE_MAXIMIZED_HORZ) or
               (AEvent.Data32[2] = FEwmh._NET_WM_STATE_MAXIMIZED_VERT) then
            begin
              case AEvent.Data32[0] of
                0: Cli.Restore();
                1: Cli.Maximize();
                2: if (wsMaximizedHorz in Cli.State) then Cli.Restore() else Cli.Maximize();
              end;
            end
            else if (AEvent.Data32[1] = FEwmh._NET_WM_STATE_FULLSCREEN) or
                    (AEvent.Data32[2] = FEwmh._NET_WM_STATE_FULLSCREEN) then
            begin
              case AEvent.Data32[0] of
                0: Cli.SetFullscreen(False);
                1: Cli.SetFullscreen(True);
                2: Cli.SetFullscreen(not (wsFullscreen in Cli.State));
              end;
            end
            else if (AEvent.Data32[1] = FEwmh._NET_WM_STATE_HIDDEN) or
                    (AEvent.Data32[2] = FEwmh._NET_WM_STATE_HIDDEN) then
            begin
              case AEvent.Data32[0] of
                0: Cli.Unminimize();
                1: Cli.Minimize();
                2: if (wsMinimized in Cli.State) then Cli.Unminimize() else Cli.Minimize();
              end;
            end
            else if (AEvent.Data32[1] = FEwmh._NET_WM_STATE_ABOVE) or
                    (AEvent.Data32[2] = FEwmh._NET_WM_STATE_ABOVE) then
            begin
              case AEvent.Data32[0] of
                0: Exclude(Cli.FState, wsAbove);
                1: Include(Cli.FState, wsAbove);
                2: if (wsAbove in Cli.State) then Exclude(Cli.FState, wsAbove) else Include(Cli.FState, wsAbove);
              end;
              Cli.UpdateEWMHState();
              DoOnClientPropertiesChanged(Cli);
            end
            else if (AEvent.Data32[1] = FEwmh._NET_WM_STATE_SHADED) or
                    (AEvent.Data32[2] = FEwmh._NET_WM_STATE_SHADED) then
            begin
              case AEvent.Data32[0] of
                0: Exclude(Cli.FState, wsShaded);
                1: Include(Cli.FState, wsShaded);
                2: if (wsShaded in Cli.State) then Exclude(Cli.FState, wsShaded) else Include(Cli.FState, wsShaded);
              end;
              Cli.UpdateEWMHState();
              DoOnClientPropertiesChanged(Cli);
            end;
          end;
        end
        else if AEvent.MessageType = FEwmh._NET_SHOWING_DESKTOP then
        begin
          if AEvent.Data32[0] <> 0 then
          begin
            for I := 0 to FClients.Count - 1 do
            begin
              Cli := TX11WMClient(FClients[I]);
              if not (wsMinimized in Cli.State) and Cli.IsReparented and
                 Cli.ShouldBeVisibleOnDesktop(FCurrentDesktop) then
                Cli.Minimize();
            end;
          end
          else
          begin
            for I := 0 to FClients.Count - 1 do
            begin
              Cli := TX11WMClient(FClients[I]);
              if (wsMinimized in Cli.State) and Cli.ShouldBeVisibleOnDesktop(FCurrentDesktop) then
                Cli.Unminimize();
            end;
          end;
          if FConn <> nil then
          begin
            ShowDeskVal := AEvent.Data32[0];
            X11ChangeProperty(FConn, FRootWindow, FEwmh._NET_SHOWING_DESKTOP, X11_ATOM_CARDINAL, 32, @ShowDeskVal, 1);
            FConn.Flush();
          end;
        end
        else if AEvent.MessageType = FEwmh._NET_WM_MOVERESIZE then
        begin
          Cli := FindClientByClientWindow(AEvent.Window);
          if Cli = nil then Cli := FindClient(AEvent.Window);
          if Cli <> nil then
          begin
            Dir := AEvent.Data32[2];
            if Dir = 11 then
            begin
              if FDragClient = Cli then
                EndDrag();
            end
            else
            begin
              case Dir of
                0: reqDragMode := dmResizeTopLeft;
                1: reqDragMode := dmResizeTop;
                2: reqDragMode := dmResizeTopRight;
                3: reqDragMode := dmResizeRight;
                4: reqDragMode := dmResizeBottomRight;
                5: reqDragMode := dmResizeBottom;
                6: reqDragMode := dmResizeBottomLeft;
                7: reqDragMode := dmResizeLeft;
                8, 10: reqDragMode := dmMove;
                9: reqDragMode := dmResizeBottomRight;
              else
                reqDragMode := dmNone;
              end;

              if reqDragMode <> dmNone then
              begin
                Cli.Activate();
                BeginDrag(Cli, reqDragMode, Int32(AEvent.Data32[0]), Int32(AEvent.Data32[1]));
              end;
            end;
          end;
        end
        else if AEvent.MessageType = FEwmh._NET_MOVERESIZE_WINDOW then
        begin
          Cli := FindClientByClientWindow(AEvent.Window);
          if Cli = nil then Cli := FindClient(AEvent.Window);
          if Cli <> nil then
          begin
            isMaximizedOrTiled := (wsMaximizedHorz in Cli.State) or (wsMaximizedVert in Cli.State) or
                                  (wsFullscreen in Cli.State) or (wsTiledLeft in Cli.State) or (wsTiledRight in Cli.State) or
                                  (wsShaded in Cli.State);
            if Cli.IsDecorated() then
            begin
              if Cli.ExtendedClientArea then
              begin
                newX := Cli.CurrentRect.X + FFrameMetrics.BorderWidth;
                newY := Cli.CurrentRect.Y + FFrameMetrics.BorderWidth;
                newW := Cli.CurrentRect.Width - (FFrameMetrics.BorderWidth * 2);
                newH := Cli.CurrentRect.Height - (FFrameMetrics.BorderWidth * 2);
              end
              else
              begin
                newX := Cli.CurrentRect.X + FFrameMetrics.Insets.Left;
                newY := Cli.CurrentRect.Y + FFrameMetrics.Insets.Top;
                newW := Cli.CurrentRect.Width - FFrameMetrics.Insets.Left - FFrameMetrics.Insets.Right;
                newH := Cli.CurrentRect.Height - FFrameMetrics.Insets.Top - FFrameMetrics.Insets.Bottom;
              end;

              if (AEvent.Data32[0] and (1 shl 8)) <> 0 then newX := Int32(AEvent.Data32[1]);
              if (AEvent.Data32[0] and (1 shl 9)) <> 0 then newY := Int32(AEvent.Data32[2]);
              if Cli.CanResize then
              begin
                if (AEvent.Data32[0] and (1 shl 10)) <> 0 then newW := Int32(AEvent.Data32[3]);
                if (AEvent.Data32[0] and (1 shl 11)) <> 0 then newH := Int32(AEvent.Data32[4]);
              end;

              if Cli.ExtendedClientArea then
                FrameRect := TX11WMRect.Create(
                  newX, newY,
                  newW + (FFrameMetrics.BorderWidth * 2),
                  newH + (FFrameMetrics.BorderWidth * 2)
                )
              else
                FrameRect := FFrameMetrics.ClientToFrameRect(TX11WMRect.Create(newX, newY, newW, newH));
              if FrameRect.Y < 0 then FrameRect.Y := 0;

              if isMaximizedOrTiled then
              begin
                if not (wsShaded in Cli.State) then
                  Cli.RestoredRect := FrameRect;
                SendSyntheticConfigureNotify(Cli);
              end
              else
              begin
                Cli.SetGeometry(FrameRect.X, FrameRect.Y, FrameRect.Width, FrameRect.Height);
                SendSyntheticConfigureNotify(Cli);
              end;
            end
            else
            begin
              newX := Cli.CurrentRect.X;
              newY := Cli.CurrentRect.Y;
              newW := Cli.CurrentRect.Width;
              newH := Cli.CurrentRect.Height;

              if (AEvent.Data32[0] and (1 shl 8)) <> 0 then newX := Int32(AEvent.Data32[1]);
              if (AEvent.Data32[0] and (1 shl 9)) <> 0 then newY := Int32(AEvent.Data32[2]);
              if Cli.CanResize then
              begin
                if (AEvent.Data32[0] and (1 shl 10)) <> 0 then newW := Int32(AEvent.Data32[3]);
                if (AEvent.Data32[0] and (1 shl 11)) <> 0 then newH := Int32(AEvent.Data32[4]);
              end;

              if isMaximizedOrTiled then
              begin
                if not (wsShaded in Cli.State) then
                  Cli.RestoredRect := TX11WMRect.Create(newX, newY, newW, newH);
                SendSyntheticConfigureNotify(Cli);
              end
              else
              begin
                Cli.SetGeometry(newX, newY, newW, newH);
                SendSyntheticConfigureNotify(Cli);
              end;
            end;
          end;
        end
        else if AEvent.MessageType = FEwmh._NET_REQUEST_FRAME_EXTENTS then
        begin
          Cli := FindClientByClientWindow(AEvent.Window);
          if (Cli <> nil) and (not Cli.IsDecorated()) then
          begin
            FrameExtentsData[0] := 0; FrameExtentsData[1] := 0;
            FrameExtentsData[2] := 0; FrameExtentsData[3] := 0;
          end
          else if (Cli <> nil) and Cli.ExtendedClientArea then
          begin
            FrameExtentsData[0] := UInt32(FFrameMetrics.BorderWidth);
            FrameExtentsData[1] := UInt32(FFrameMetrics.BorderWidth);
            FrameExtentsData[2] := 0;
            FrameExtentsData[3] := UInt32(FFrameMetrics.BorderWidth);
          end
          else
          begin
            FrameExtentsData[0] := UInt32(FFrameMetrics.Insets.Left);
            FrameExtentsData[1] := UInt32(FFrameMetrics.Insets.Right);
            FrameExtentsData[2] := UInt32(FFrameMetrics.Insets.Top);
            FrameExtentsData[3] := UInt32(FFrameMetrics.Insets.Bottom);
          end;
          if FConn <> nil then
          begin
            FEwmh.SetFrameExtents(AEvent.Window, FrameExtentsData[0], FrameExtentsData[1], FrameExtentsData[2], FrameExtentsData[3]);
            FConn.Flush();
          end;
        end;
      end;

      if (FAtomWMChangeState <> 0) and (AEvent.MessageType = FAtomWMChangeState) then
      begin
        Cli := FindClient(AEvent.Window);
        if (Cli <> nil) and (AEvent.Data32[0] = X11_ICCCM_WM_STATE_ICONIC) then
          Cli.Minimize();
      end;
      Result := True;
    end;

    xekPropertyNotify:
    begin
      Cli := FindClient(AEvent.Window);
      if Cli <> nil then
      begin
        if (AEvent.Atom = FAtomNetWmStrut) or (AEvent.Atom = FAtomNetWmStrutPartial) then
        begin
          ReadClientProperties(Cli);
          RecomputeWorkarea();
        end
        else if (AEvent.Atom = FAtomMotifWmHints) or
                (AEvent.Atom = X11_ATOM_WM_NORMAL_HINTS) or
                (AEvent.Atom = X11_ATOM_WM_TRANSIENT_FOR) or
                (AEvent.Atom = FAtomNetWmExtendedClientArea) or
                (AEvent.Atom = FAtomNetWmStateExtendedClientArea) or
                (FEwmhInitialized and (FEwmh <> nil) and ((AEvent.Atom = FEwmh._NET_WM_WINDOW_TYPE) or (AEvent.Atom = FEwmh._NET_WM_STATE))) then
        begin
          ReadClientProperties(Cli);
          DoOnClientPropertiesChanged(Cli);
        end
        else if FEwmhInitialized and (FEwmh <> nil) and ((AEvent.Atom = FEwmh._NET_WM_NAME) or (AEvent.Atom = X11_ATOM_WM_NAME)) then
        begin
          ReadClientProperties(Cli);
          DoOnClientPropertiesChanged(Cli);
        end
        else if FEwmhInitialized and (FEwmh <> nil) and (AEvent.Atom = FEwmh._NET_WM_ICON_GEOMETRY) then
        begin
          ReadClientProperties(Cli);
          DoOnClientPropertiesChanged(Cli);
        end;
      end;
      Result := True;
    end;
  end;
end;

procedure TX11WindowManager.CreateWakeupPipe();
var
  fds: array[0..1] of cint;
begin
  if FWakeupPipeValid then Exit;

  if libc_pipe(@fds[0]) <> 0 then
  begin
    FWakeupPipe[0] := -1;
    FWakeupPipe[1] := -1;
    FWakeupPipeValid := False;
    Exit;
  end;

  FWakeupPipe[0] := fds[0];
  FWakeupPipe[1] := fds[1];
  libc_fcntl(FWakeupPipe[0], LIBC_F_SETFL, LIBC_O_NONBLOCK);
  libc_fcntl(FWakeupPipe[1], LIBC_F_SETFL, LIBC_O_NONBLOCK);
  FWakeupPipeValid := True;
end;

procedure TX11WindowManager.CloseWakeupPipe();
begin
  if not FWakeupPipeValid then Exit;
  if FWakeupPipe[0] >= 0 then libc_close(FWakeupPipe[0]);
  if FWakeupPipe[1] >= 0 then libc_close(FWakeupPipe[1]);
  FWakeupPipe[0] := -1;
  FWakeupPipe[1] := -1;
  FWakeupPipeValid := False;
end;

// Async-signal-safe: only sets flags and writes a single byte. No allocation,
// no stdio, no locks — the previous implementation called WriteLn and Halt from
// the handler, both of which are unsafe while blocked in the event pump.
procedure TX11WindowManager.RequestShutdown();
var
  b: Byte;
begin
  FShutdownRequested := True;
  FIsRunning := False;
  if FWakeupPipeValid then
  begin
    b := 1;
    libc_write(FWakeupPipe[1], @b, 1);
  end;
end;

procedure TX11WindowManager.DrainWakeupPipe();
var
  buf: array[0..63] of Byte;
  n: cssize_t;
begin
  if not FWakeupPipeValid then Exit;
  repeat
    n := libc_read(FWakeupPipe[0], @buf[0], SizeOf(buf));
  until n <= 0;
end;

// One pump cycle: drain already-queued events, then poll() on the X socket and
// the wakeup pipe. Returns True when at least one event was processed.

function TX11WindowManager.PumpEventsOnce(const ATimeoutMs: Int32): Boolean;
var
  RawEv: TBytes;
  xFd: cint;
  pfds: array[0..1] of TPollFD;
  nfds: Int32;
  xIdx: Int32;
  wakeIdx: Int32;
  n: cint;
  drained: Int32;
begin
  Result := False;
  if (FConn = nil) or (not FConn.Connected) then Exit;

  drained := 0;
  repeat
    if not FConn.PollRawEvent(RawEv) then Break;
    ProcessRawEvent(RawEv);
    Result := True;
    Inc(drained);
    if drained >= MAX_EVENTS_PER_PUMP then Break;
  until False;

  if Result then Exit;

  xFd := FConn.Fd;
  nfds := 0;
  xIdx := -1;
  wakeIdx := -1;
  if xFd >= 0 then
  begin
    xIdx := nfds;
    pfds[nfds].fd := xFd;
    pfds[nfds].events := LIBC_POLLIN;
    pfds[nfds].revents := 0;
    Inc(nfds);
  end;
  if FWakeupPipeValid and (FWakeupPipe[0] >= 0) then
  begin
    wakeIdx := nfds;
    pfds[nfds].fd := FWakeupPipe[0];
    pfds[nfds].events := LIBC_POLLIN;
    pfds[nfds].revents := 0;
    Inc(nfds);
  end;

  if nfds > 0 then
    n := libc_poll(@pfds[0], csize_t(nfds), cint(ATimeoutMs))
  else
    n := 0;
  if n < 0 then Exit;
  if n = 0 then Exit;

  if (wakeIdx >= 0) and ((pfds[wakeIdx].revents and (LIBC_POLLIN or $18)) <> 0) then
  begin
    DrainWakeupPipe();
    if FShutdownRequested then
    begin
      FIsRunning := False;
      Exit;
    end;
  end;

  if (xIdx >= 0) and ((pfds[xIdx].revents and (LIBC_POLLIN or $18)) <> 0) then
  begin
    drained := 0;
    repeat
      if not FConn.PollRawEvent(RawEv) then Break;
      ProcessRawEvent(RawEv);
      Result := True;
      Inc(drained);
      if drained >= MAX_EVENTS_PER_PUMP then Break;
    until False;

    if (drained = 0) and (not FConn.Connected) then
    begin
      FIsRunning := False;
      Exit;
    end;
  end;
end;

procedure TX11WindowManager.DoOnTick(const AElapsedMs: Int32);
begin
  // Default: no periodic work.
end;

procedure TX11WindowManager.Run();
var
  started: TInstant;
  nowInst: TInstant;
  elapsed: Int32;
begin
  if FConn = nil then Exit;

  CreateWakeupPipe();
  FShutdownRequested := False;
  FIsRunning := True;
  started := InstantNow();

  try
    while FIsRunning do
    begin
      PumpEventsOnce(FTickIntervalMs);

      nowInst := InstantNow();
      elapsed := Int32(nowInst.Subtract(started).TotalMilliseconds());
      started := nowInst;
      if FIsRunning then
        DoOnTick(elapsed);
    end;
  finally
    FIsRunning := False;
    CloseWakeupPipe();
  end;
end;

procedure TX11WindowManager.Stop();
begin
  // Stop() may be called from another thread or from a timer callback, so it must
  // wake the pump rather than merely clearing a flag the pump never re-reads.
  RequestShutdown();
end;


procedure TX11WindowManager.SwitchDesktop(const ANewDesktop: Int32);
var
  OldDesktop, I: Int32;
  Cli: TX11WMClient;
begin
  if (ANewDesktop < 0) or (ANewDesktop >= FDesktopCount) or (ANewDesktop = FCurrentDesktop) then Exit;

  OldDesktop := FCurrentDesktop;
  FCurrentDesktop := ANewDesktop;

  for I := 0 to FClients.Count - 1 do
  begin
    Cli := TX11WMClient(FClients[I]);
    if Cli.ShouldBeVisibleOnDesktop(FCurrentDesktop) then
    begin
      if (not (wsMinimized in Cli.State)) and (FConn <> nil) then
      begin
        if Cli.IsReparented and (Cli.FrameWindow <> 0) then
          X11MapWindow(FConn, Cli.FrameWindow);
        X11MapWindow(FConn, Cli.ClientWindow);
        if Cli.ResizeWindow <> 0 then
          X11MapWindow(FConn, Cli.ResizeWindow);
      end;
    end
    else
    begin
      if FConn <> nil then
      begin
        Inc(Cli.FIgnoreUnmap);
        if Cli.IsReparented and (Cli.FrameWindow <> 0) then
          X11UnmapWindow(FConn, Cli.FrameWindow);
        X11UnmapWindow(FConn, Cli.ClientWindow);
        if Cli.ResizeWindow <> 0 then
          X11UnmapWindow(FConn, Cli.ResizeWindow);
      end;
      if FActiveClient = Cli then
        FActiveClient := nil;
    end;
  end;

  if FConn <> nil then
  begin
    RefreshEWMHDesktop();
    FConn.Flush();
  end;

  DoOnDesktopChanged(OldDesktop, FCurrentDesktop);
end;

procedure TX11WindowManager.SetDesktopCount(const ACount: Int32);
begin
  if ACount < 1 then Exit;
  FDesktopCount := ACount;
  while FDesktopNames.Count < FDesktopCount do
    FDesktopNames.Add(IntToStr(FDesktopNames.Count + 1));
  while FDesktopNames.Count > FDesktopCount do
    FDesktopNames.Delete(FDesktopNames.Count - 1);

  if FCurrentDesktop >= FDesktopCount then
    SwitchDesktop(FDesktopCount - 1)
  else
    RefreshEWMHDesktop();
end;

procedure TX11WindowManager.SyncActiveClientFromFocus(const AClient: TX11WMClient);
var
  OldCli: TX11WMClient;
begin
  if AClient = nil then Exit;
  if AClient = FActiveClient then Exit;

  if not AClient.IsReparented and not AClient.Borderless and
     not (AClient.WindowType in [wtNormal, wtDialog, wtUtility]) and
     (AClient.WindowType <> wtDesktop) then Exit;
  if wsMinimized in AClient.State then Exit;

  FSyncingFocus := True;
  try
    OldCli := FActiveClient;
    if OldCli <> nil then
      Exclude(OldCli.FState, wsFocused);

    FActiveClient := AClient;
    Include(AClient.FState, wsFocused);

    if FConn <> nil then
    begin
      RefreshEWMHActiveWindow();
      FConn.Flush();
    end;

    DoOnClientActivated(AClient);
  finally
    FSyncingFocus := False;
  end;
end;

procedure TX11WindowManager.SetActiveClient(const AClient: TX11WMClient);
begin
  if FActiveClient = AClient then Exit;
  if AClient <> nil then
    AClient.Activate()
  else
  begin
    if FActiveClient <> nil then
      Exclude(FActiveClient.FState, wsFocused);
    FActiveClient := nil;
    RefreshEWMHActiveWindow();
  end;
end;

procedure TX11WindowManager.BeginDrag(const AClient: TX11WMClient; const AMode: TX11DragMode; const ARootX, ARootY: Int32);
var
  dragCursor: UInt32;
  grabStatus: Byte;
  grabbed: Boolean;
begin
  if (AClient = nil) or (AMode = dmNone) then Exit;
  if AClient.WindowType in [wtDesktop, wtDock] then Exit;
  if (AMode <> dmMove) and (not AClient.CanResize) then Exit;

  dragCursor := CursorForDragMode(AMode);

  grabbed := True;
  if FConn <> nil then
  begin
    grabStatus := X11GrabPointerSync(
      FConn, FRootWindow, False,
      UInt16(X11_EVENT_MASK_BUTTON_RELEASE or X11_EVENT_MASK_POINTER_MOTION),
      X11_GRAB_MODE_ASYNC, X11_GRAB_MODE_ASYNC,
      FRootWindow, dragCursor, X11_CURRENT_TIME
    );
    if grabStatus <> 0 then
    begin
      if FDragGrabFailureHook <> nil then
        FDragGrabFailureHook(grabStatus);
      if grabStatus = 1 then
        X11UngrabPointer(FConn, X11_CURRENT_TIME);
      FConn.Flush();
      Exit;
    end;
    grabbed := True;
  end;

  if not grabbed then Exit;

  FDragClient := AClient;
  FDragMode := AMode;
  FDragStartPointer := TX11WMPoint.Create(ARootX, ARootY);
  FDragStartRect := AClient.CurrentRect;

  if FConn <> nil then
    FConn.Flush();
end;

procedure TX11WindowManager.UpdateDrag(const ARootX, ARootY: Int32);
var
  DeltaX, DeltaY: Int32;
  NewX, NewY, NewW, NewH: Int32;
  MinW, MinH: Int32;
begin
  if (FDragClient = nil) or (FDragMode = dmNone) then Exit;
  if (FDragMode <> dmMove) and (not FDragClient.CanResize) then Exit;

  DeltaX := ARootX - FDragStartPointer.X;
  DeltaY := ARootY - FDragStartPointer.Y;

  if FDragMode = dmMove then
  begin
    FDragClient.Move(FDragStartRect.X + DeltaX, FDragStartRect.Y + DeltaY);
    Exit;
  end;

  NewX := FDragStartRect.X;
  NewY := FDragStartRect.Y;
  NewW := FDragStartRect.Width;
  NewH := FDragStartRect.Height;

  MinW := 100;
  MinH := 40;
  if (FDragClient.MinSize.X > 0) and (MinW < FDragClient.MinSize.X) then
    MinW := FDragClient.MinSize.X;
  if (FDragClient.MinSize.Y > 0) and (MinH < FDragClient.MinSize.Y) then
    MinH := FDragClient.MinSize.Y;

  case FDragMode of
    dmResize, dmResizeBottomRight:
    begin
      NewW := FDragStartRect.Width + DeltaX;
      NewH := FDragStartRect.Height + DeltaY;
    end;

    dmResizeRight:
    begin
      NewW := FDragStartRect.Width + DeltaX;
    end;

    dmResizeBottom:
    begin
      NewH := FDragStartRect.Height + DeltaY;
    end;

    dmResizeLeft:
    begin
      NewW := FDragStartRect.Width - DeltaX;
    end;

    dmResizeTop:
    begin
      NewH := FDragStartRect.Height - DeltaY;
    end;

    dmResizeTopLeft:
    begin
      NewW := FDragStartRect.Width - DeltaX;
      NewH := FDragStartRect.Height - DeltaY;
    end;

    dmResizeTopRight:
    begin
      NewW := FDragStartRect.Width + DeltaX;
      NewH := FDragStartRect.Height - DeltaY;
    end;

    dmResizeBottomLeft:
    begin
      NewW := FDragStartRect.Width - DeltaX;
      NewH := FDragStartRect.Height + DeltaY;
    end;
  end;

  // If window is in a tiled state, height and top edge are locked to full screen
  if (wsTiledLeft in FDragClient.State) or (wsTiledRight in FDragClient.State) then
  begin
    NewH := FDragStartRect.Height;
    if (wsTiledRight in FDragClient.State) and (NewW > FDragStartRect.X + FDragStartRect.Width - 50) then
      NewW := FDragStartRect.X + FDragStartRect.Width - 50;
    if (wsTiledLeft in FDragClient.State) and FHasScreen and (NewW > FScreenWidth - 50) then
      NewW := FScreenWidth - 50;
  end;

  if NewW < MinW then NewW := MinW;
  if NewH < MinH then NewH := MinH;
  if (FDragClient.MaxSize.X > 0) and (NewW > FDragClient.MaxSize.X) then
    NewW := FDragClient.MaxSize.X;
  if (FDragClient.MaxSize.Y > 0) and (NewH > FDragClient.MaxSize.Y) then
    NewH := FDragClient.MaxSize.Y;

  case FDragMode of
    dmResizeLeft, dmResizeTopLeft, dmResizeBottomLeft:
      NewX := FDragStartRect.X + (FDragStartRect.Width - NewW);
  end;

  if not ((wsTiledLeft in FDragClient.State) or (wsTiledRight in FDragClient.State)) then
  begin
    case FDragMode of
      dmResizeTop, dmResizeTopLeft, dmResizeTopRight:
        NewY := FDragStartRect.Y + (FDragStartRect.Height - NewH);
    end;
  end
  else
    NewY := FDragStartRect.Y;

  FDragClient.SetGeometry(NewX, NewY, NewW, NewH);
end;

procedure TX11WindowManager.UpdateDragOrigin(const ARootX, ARootY: Int32; const ARect: TX11WMRect);
begin
  FDragStartPointer := TX11WMPoint.Create(ARootX, ARootY);
  FDragStartRect := ARect;
end;

procedure TX11WindowManager.EndDrag();
begin
  if FDragMode = dmNone then Exit;

  if (FDragClient <> nil) and
     not ((wsMaximizedHorz in FDragClient.State) or (wsMaximizedVert in FDragClient.State) or
          (wsFullscreen in FDragClient.State) or (wsTiledLeft in FDragClient.State) or
          (wsTiledRight in FDragClient.State)) then
  begin
    if wsShaded in FDragClient.State then
    begin
      FDragClient.FRestoredRect.X := FDragClient.FCurrentRect.X;
      FDragClient.FRestoredRect.Y := FDragClient.FCurrentRect.Y;
      FDragClient.FRestoredRect.Width := FDragClient.FCurrentRect.Width;
    end
    else
      FDragClient.RestoredRect := FDragClient.CurrentRect;
  end;

  if FConn <> nil then
  begin
    X11UngrabPointer(FConn, X11_CURRENT_TIME);
    FConn.Flush();
  end;

  FDragClient := nil;
  FDragMode := dmNone;
end;

procedure TX11WindowManager.DoOnClientMapped(const AClient: TX11WMClient);
begin
  // Subclasses override
end;

procedure TX11WindowManager.DoOnClientUnmapped(const AClient: TX11WMClient);
begin
  // Subclasses override
end;

// Move a client to the front of the MRU order. Called whenever a client becomes
// active, so MRU[0] is always the current window and MRU[1] the previous one.
procedure TX11WindowManager.TouchMru(const AClient: TX11WMClient);
var
  Idx: Int32;
begin
  if AClient = nil then Exit;
  Idx := FMruClients.IndexOf(AClient);
  if Idx >= 0 then
    FMruClients.Delete(Idx);
  FMruClients.Insert(0, AClient);
end;

procedure TX11WindowManager.RemoveFromMru(const AClient: TX11WMClient);
var
  Idx: Int32;
begin
  if AClient = nil then Exit;
  Idx := FMruClients.IndexOf(AClient);
  if Idx >= 0 then
    FMruClients.Delete(Idx);
end;

procedure TX11WindowManager.DoOnClientActivated(const AClient: TX11WMClient);
begin
  // Keep MRU order current; subclasses override for their own bookkeeping.
  TouchMru(AClient);
end;

procedure TX11WindowManager.DoOnClientConfigure(const AClient: TX11WMClient);
begin
  // Subclasses override
end;

procedure TX11WindowManager.DoOnClientMinimized(const AClient: TX11WMClient);
begin
  // Subclasses override
end;

procedure TX11WindowManager.DoOnClientRestored(const AClient: TX11WMClient);
begin
  // Subclasses override
end;

procedure TX11WindowManager.DoOnBeforeClientStateChange(const AClient: TX11WMClient);
begin
  // Subclasses override
end;

procedure TX11WindowManager.DoOnClientMaximized(const AClient: TX11WMClient; const AOldRect: TX11WMRect);
begin
  // Subclasses override
end;

procedure TX11WindowManager.DoOnClientRestoredFromMaximized(const AClient: TX11WMClient; const AOldRect: TX11WMRect);
begin
  // Subclasses override
end;

procedure TX11WindowManager.DoOnClientTiled(const AClient: TX11WMClient; const AOldRect: TX11WMRect);
begin
  // Subclasses override
end;

procedure TX11WindowManager.DoOnClientRestoredFromTiled(const AClient: TX11WMClient; const AOldRect: TX11WMRect);
begin
  // Subclasses override
end;

procedure TX11WindowManager.DoOnDesktopChanged(const AOldDesktop, ANewDesktop: Int32);
begin
  // Subclasses override
end;

procedure TX11WindowManager.DoOnFramePaint(const AClient: TX11WMClient; const ARect: TX11WMRect);
begin
  if Assigned(FOnFramePaint) then
    FOnFramePaint(Self, AClient, ARect);
end;

procedure TX11WindowManager.DoOnClientPropertiesChanged(const AClient: TX11WMClient);
begin
  // Virtual method for subclasses (e.g. TWMSamaCompositingWM) to repaint frame/buttons
end;

end.