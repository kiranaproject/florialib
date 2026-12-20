unit Floria.X11.Core;

// Floria.X11.Core
// ===============
// Pure Pascal high-level X11 core requests, batched atom interning, window/pixmap/GC
// lifecycle, property codecs, PutImage/GetImage, MIT-SHM AttachFd/ShmPutImage,
// and core event decoding.

interface

uses
  SysUtils, Floria.DynLib, Floria.X11.Wire;

const
  X11_WINDOW_CLASS_COPY_FROM_PARENT = 0;
  X11_WINDOW_CLASS_INPUT_OUTPUT     = 1;
  X11_WINDOW_CLASS_INPUT_ONLY       = 2;

  X11_CW_BACK_PIXMAP       = $00000001;
  X11_CW_BACK_PIXEL        = $00000002;
  X11_CW_BORDER_PIXMAP     = $00000004;
  X11_CW_BORDER_PIXEL      = $00000008;
  X11_CW_BIT_GRAVITY       = $00000010;
  X11_CW_WIN_GRAVITY       = $00000020;
  X11_CW_BACKING_STORE     = $00000040;
  X11_CW_BACKING_PLANES    = $00000080;
  X11_CW_BACKING_PIXEL     = $00000100;
  X11_CW_OVERRIDE_REDIRECT = $00000200;
  X11_CW_SAVE_UNDER        = $00000400;
  X11_CW_EVENT_MASK        = $00000800;
  X11_CW_DONT_PROPAGATE    = $00001000;
  X11_CW_COLORMAP          = $00002000;
  X11_CW_CURSOR            = $00004000;

  X11_CONFIG_X             = $0001;
  X11_CONFIG_Y             = $0002;
  X11_CONFIG_WIDTH         = $0004;
  X11_CONFIG_HEIGHT        = $0008;
  X11_CONFIG_BORDER_WIDTH  = $0010;
  X11_CONFIG_SIBLING       = $0020;
  X11_CONFIG_STACK_MODE    = $0040;

  X11_STACK_ABOVE          = 0;
  X11_STACK_BELOW          = 1;

  X11_EVENT_MASK_NO_EVENT              = $00000000;
  X11_EVENT_MASK_KEY_PRESS             = $00000001;
  X11_EVENT_MASK_KEY_RELEASE           = $00000002;
  X11_EVENT_MASK_BUTTON_PRESS          = $00000004;
  X11_EVENT_MASK_BUTTON_RELEASE        = $00000008;
  X11_EVENT_MASK_ENTER_WINDOW          = $00000010;
  X11_EVENT_MASK_LEAVE_WINDOW          = $00000020;
  X11_EVENT_MASK_POINTER_MOTION        = $00000040;
  X11_EVENT_MASK_POINTER_MOTION_HINT   = $00000080;
  X11_EVENT_MASK_BUTTON_MOTION         = $00002000;
  X11_EVENT_MASK_EXPOSURE              = $00008000;
  X11_EVENT_MASK_VISIBILITY_CHANGE     = $00010000;
  X11_EVENT_MASK_STRUCTURE_NOTIFY      = $00020000;
  X11_EVENT_MASK_RESIZE_REDIRECT       = $00040000;
  X11_EVENT_MASK_SUBSTRUCTURE_NOTIFY   = $00080000;
  X11_EVENT_MASK_SUBSTRUCTURE_REDIRECT = $00100000;
  X11_EVENT_MASK_FOCUS_CHANGE          = $00200000;
  X11_EVENT_MASK_PROPERTY_CHANGE       = $00400000;

  X11_PROP_MODE_REPLACE = 0;
  X11_PROP_MODE_PREPEND = 1;
  X11_PROP_MODE_APPEND  = 2;

  X11_IMAGE_FORMAT_ZPIXMAP = 2;

  X11_EV_KEY_PRESS         = 2;
  X11_EV_KEY_RELEASE       = 3;
  X11_EV_BUTTON_PRESS      = 4;
  X11_EV_BUTTON_RELEASE    = 5;
  X11_EV_MOTION_NOTIFY     = 6;
  X11_EV_ENTER_NOTIFY      = 7;
  X11_EV_LEAVE_NOTIFY      = 8;
  X11_EV_FOCUS_IN          = 9;
  X11_EV_FOCUS_OUT         = 10;
  X11_EV_EXPOSE            = 12;
  X11_EV_DESTROY_NOTIFY    = 17;
  X11_EV_UNMAP_NOTIFY      = 18;
  X11_EV_MAP_NOTIFY        = 19;
  X11_EV_MAP_REQUEST       = 20;
  X11_EV_REPARENT_NOTIFY   = 21;
  X11_EV_CONFIGURE_NOTIFY  = 22;
  X11_EV_CONFIGURE_REQUEST = 23;
  X11_EV_PROPERTY_NOTIFY   = 28;
  X11_EV_SELECTION_CLEAR   = 29;
  X11_EV_SELECTION_REQUEST = 30;
  X11_EV_SELECTION_NOTIFY  = 31;
  X11_EV_CLIENT_MESSAGE    = 33;
  X11_EV_MAPPING_NOTIFY    = 34;

  X11_ATOM_NONE      = 0;
  X11_ATOM_ANY       = 0;
  X11_ATOM_PRIMARY   = 1;
  X11_ATOM_SECONDARY = 2;
  X11_ATOM_ATOM      = 4;
  X11_ATOM_CARDINAL  = 6;
  X11_ATOM_PIXMAP    = 20;
  X11_ATOM_STRING    = 31;
  X11_ATOM_WINDOW    = 33;

  X11_CURRENT_TIME          = 0;
  X11_INPUT_FOCUS_NONE      = 0;
  X11_INPUT_FOCUS_PTR_ROOT  = 1;
  X11_INPUT_FOCUS_PARENT    = 2;

  X11_GRAB_MODE_SYNC        = 0;
  X11_GRAB_MODE_ASYNC       = 1;
  X11_GRAB_ANY              = 0;
  X11_BUTTON_ANY            = 0;

  X11_ALLOW_ASYNC_POINTER   = 0;
  X11_ALLOW_SYNC_POINTER    = 1;
  X11_ALLOW_REPLAY_POINTER  = 2;
  X11_ALLOW_ASYNC_KEYBOARD  = 3;
  X11_ALLOW_SYNC_KEYBOARD   = 4;
  X11_ALLOW_REPLAY_KEYBOARD = 5;
  X11_ALLOW_ASYNC_BOTH      = 6;
  X11_ALLOW_SYNC_BOTH       = 7;

  X11_MAP_STATE_UNMAPPED    = 0;
  X11_MAP_STATE_UNVIEWABLE  = 1;
  X11_MAP_STATE_VIEWABLE    = 2;

  X11_GRAVITY_NORTH_WEST    = 1;

  X11_MOD_MASK_SHIFT        = $0001;
  X11_MOD_MASK_LOCK         = $0002;
  X11_MOD_MASK_CONTROL      = $0004;
  X11_MOD_MASK_1            = $0008;
  X11_MOD_MASK_2            = $0010;
  X11_MOD_MASK_3            = $0020;
  X11_MOD_MASK_4            = $0040;
  X11_MOD_MASK_5            = $0080;
  X11_MOD_MASK_ANY          = $8000;

  X11_SET_MODE_INSERT       = 0;
  X11_SET_MODE_DELETE       = 1;

type
  TBytes = Floria.X11.Wire.TBytes;
  TX11UInt32Array = array of UInt32;

  TX11Rect = record
    X     : Int16;
    Y     : Int16;
    Width : UInt16;
    Height: UInt16;
  end;

  TX11Geometry = record
    Depth       : Byte;
    Root        : UInt32;
    X           : Int16;
    Y           : Int16;
    Width       : UInt16;
    Height      : UInt16;
    BorderWidth : UInt16;
  end;

  TX11WindowAttributes = record
    Visual            : UInt32;
    WindowClass       : UInt16;
    MapState          : Byte;
    OverrideRedirect  : Boolean;
    Colormap          : UInt32;
    YourEventMask     : UInt32;
    AllEventMasks     : UInt32;
  end;

  TX11QueryTreeResult = record
    Root     : UInt32;
    Parent   : UInt32;
    Children : TX11UInt32Array;
  end;

  TX11PointerQuery = record
    SameScreen : Boolean;
    Root       : UInt32;
    Child      : UInt32;
    RootX      : Int16;
    RootY      : Int16;
    WinX       : Int16;
    WinY       : Int16;
    Mask       : UInt16;
  end;

  TX11PropertyData = record
    PropType   : UInt32;
    Format     : Byte;
    ValueCount : UInt32;
    Data       : TBytes;
  end;

  TX11ShmInfo = record
    Available   : Boolean;
    MajorOpcode : Byte;
    FirstEvent  : Byte;
    MajorVer    : UInt16;
    MinorVer    : UInt16;
    HasSharedPix: Boolean;
  end;

  TX11EventKind = (
    xekUnknown,
    xekKeyPress,
    xekKeyRelease,
    xekButtonPress,
    xekButtonRelease,
    xekMotionNotify,
    xekEnterNotify,
    xekLeaveNotify,
    xekFocusIn,
    xekFocusOut,
    xekExpose,
    xekDestroyNotify,
    xekUnmapNotify,
    xekMapNotify,
    xekMapRequest,
    xekReparentNotify,
    x11_ReservedUnused, // keeps spacing clear if inspected
    xekConfigureNotify,
    xekConfigureRequest,
    xekPropertyNotify,
    xekSelectionClear,
    xekSelectionRequest,
    xekSelectionNotify,
    xekClientMessage,
    xekMappingNotify,
    xekShmCompletion
  );

  TX11Event = record
    Kind         : TX11EventKind;
    RawType      : Byte;
    SendEvent    : Boolean;
    Sequence     : UInt16;
    Time         : UInt32;
    Root         : UInt32;
    Window       : UInt32;
    Parent       : UInt32;
    Child        : UInt32;
    Requestor    : UInt32;
    Selection    : UInt32;
    Target       : UInt32;
    PropertyAtom : UInt32;
    Atom         : UInt32;
    X            : Int32;
    Y            : Int32;
    RootX        : Int32;
    RootY        : Int32;
    Width        : Int32;
    Height       : Int32;
    BorderWidth  : Int32;
    Detail       : Byte;
    Mode         : Byte;
    State        : UInt16;
    Count        : UInt16;
    ValueMask    : UInt16;
    OverrideRedir: Boolean;
    MessageType  : UInt32;
    Data32       : array[0..4] of UInt32;
  end;

  TX11ShmSurface = record
    Active  : Boolean;
    ShmSeg  : UInt32;
    Fd      : cint;
    Pixels  : Pointer;
    ByteSize: Int64;
    Width   : Int32;
    Height  : Int32;
  end;

function X11InternAtomAsync(AConn: TX11Connection; const AName: string; AOnlyIfExists: Boolean = False): TX11Cookie;
function X11InternAtomAwait(AConn: TX11Connection; ACookie: TX11Cookie): UInt32;
function X11InternAtomsBatch(AConn: TX11Connection; const ANames: array of string): TX11UInt32Array;
function X11GetAtomNameSync(AConn: TX11Connection; AAtom: UInt32): string;

function X11CreateWindowFull(AConn: TX11Connection; ADepth: Byte; AParent: UInt32;
  AX, AY: Int16; AWidth, AHeight, ABorderWidth, AWindowClass: UInt16;
  AVisual: UInt32; AValueMask: UInt32; const AValues: array of UInt32): UInt32;
function X11CreateSimpleWindow(AConn: TX11Connection; AParent: UInt32;
  AX, AY: Int16; AWidth, AHeight: UInt16; ABackPixel, AEventMask: UInt32): UInt32;
procedure X11ChangeWindowAttributes(AConn: TX11Connection; AWindow, AValueMask: UInt32;
  const AValues: array of UInt32);
function X11ChangeWindowAttributesChecked(AConn: TX11Connection; AWindow, AValueMask: UInt32;
  const AValues: array of UInt32; out AErr: TX11RawError): Boolean;
procedure X11ConfigureWindow(AConn: TX11Connection; AWindow: UInt32; AValueMask: UInt16;
  const AValues: array of UInt32);
procedure X11MapWindow(AConn: TX11Connection; AWindow: UInt32);
procedure X11UnmapWindow(AConn: TX11Connection; AWindow: UInt32);
procedure X11ReparentWindow(AConn: TX11Connection; AWindow, AParent: UInt32; AX, AY: Int16);
procedure X11DestroyWindow(AConn: TX11Connection; AWindow: UInt32);
procedure X11KillClient(AConn: TX11Connection; AResource: UInt32);
procedure X11ClearArea(AConn: TX11Connection; AWindow: UInt32; AX, AY: Int16; AWidth, AHeight: UInt16;
  AExposures: Boolean = False);

function X11CreatePixmap(AConn: TX11Connection; ADrawable: UInt32; ADepth: Byte; AWidth, AHeight: UInt16): UInt32;
procedure X11FreePixmap(AConn: TX11Connection; APixmap: UInt32);

function X11CreateGC(AConn: TX11Connection; ADrawable: UInt32; AValueMask: UInt32 = 0): UInt32;
function X11CreateGCFull(AConn: TX11Connection; ADrawable, AValueMask: UInt32; const AValues: array of UInt32): UInt32;
procedure X11ChangeGC(AConn: TX11Connection; AGC, AValueMask: UInt32; const AValues: array of UInt32);
procedure X11SetClipRectangles(AConn: TX11Connection; AGC: UInt32; AXOrigin, AYOrigin: Int16;
  const ARects: array of TX11Rect; AOrdering: Byte = 0);
procedure X11FreeGC(AConn: TX11Connection; AGC: UInt32);

function X11CreateColormap(AConn: TX11Connection; AWindow, AVisual: UInt32; AAllocAll: Boolean = False): UInt32;
procedure X11FreeColormap(AConn: TX11Connection; AColormap: UInt32);

procedure X11ChangeProperty(AConn: TX11Connection; AWindow, AProp, AType: UInt32;
  AFormat: Byte; const AData: Pointer; AElementCount: UInt32; AMode: Byte = X11_PROP_MODE_REPLACE);
procedure X11DeleteProperty(AConn: TX11Connection; AWindow, AProp: UInt32);
function X11GetPropertySync(AConn: TX11Connection; AWindow, AProp, AReqType: UInt32;
  out AOut: TX11PropertyData; ADelete: Boolean = False): Boolean;
function X11GetPropertyString(AConn: TX11Connection; AWindow, AProp, AReqType: UInt32): string;

procedure X11SetWindowTitleUTF8(AConn: TX11Connection; AWindow, ANetWmNameAtom, AUtf8Atom: UInt32;
  const ATitle: string);
procedure X11SetWMProtocols(AConn: TX11Connection; AWindow, AWmProtocolsAtom, AAtom: UInt32);

function X11GetGeometrySync(AConn: TX11Connection; ADrawable: UInt32; out AGeom: TX11Geometry): Boolean;
function X11GetWindowAttributesSync(AConn: TX11Connection; AWindow: UInt32; out AAttr: TX11WindowAttributes): Boolean;
function X11QueryTreeSync(AConn: TX11Connection; AWindow: UInt32; out ATree: TX11QueryTreeResult): Boolean;
function X11QueryPointerSync(AConn: TX11Connection; AWindow: UInt32; out APtr: TX11PointerQuery): Boolean;
function X11TranslateCoordinatesSync(AConn: TX11Connection; ASrcWin, ADstWin: UInt32;
  ASrcX, ASrcY: Int16; out ADstX, ADstY: Int16; out AChild: UInt32): Boolean;

procedure X11SetInputFocus(AConn: TX11Connection; AFocus: UInt32; ARevertTo: Byte = X11_INPUT_FOCUS_PARENT;
  ATime: UInt32 = X11_CURRENT_TIME);
function X11GetInputFocusSync(AConn: TX11Connection; out ARevertTo: Byte): UInt32;
function X11GrabPointerSync(AConn: TX11Connection; AGrabWin: UInt32; AOwnerEvents: Boolean;
  AEventMask: UInt16; APointerMode, AKeyboardMode: Byte; AConfineTo, ACursor, ATime: UInt32): Byte;
procedure X11UngrabPointer(AConn: TX11Connection; ATime: UInt32 = X11_CURRENT_TIME);
function X11GrabKeyboardSync(AConn: TX11Connection; AGrabWin: UInt32; AOwnerEvents: Boolean;
  ATime: UInt32; APointerMode, AKeyboardMode: Byte): Byte;
procedure X11UngrabKeyboard(AConn: TX11Connection; ATime: UInt32 = X11_CURRENT_TIME);
procedure X11GrabButton(AConn: TX11Connection; AGrabWin: UInt32; AOwnerEvents: Boolean;
  AEventMask: UInt16; APointerMode, AKeyboardMode: Byte; AConfineTo, ACursor: UInt32;
  AButton: Byte; AModifiers: UInt16);
procedure X11UngrabButton(AConn: TX11Connection; AButton: Byte; AGrabWin: UInt32; AModifiers: UInt16);
procedure X11GrabKey(AConn: TX11Connection; AGrabWin: UInt32; AOwnerEvents: Boolean;
  AModifiers: UInt16; AKey: Byte; APointerMode, AKeyboardMode: Byte);
procedure X11UngrabKey(AConn: TX11Connection; AKey: Byte; AGrabWin: UInt32; AModifiers: UInt16);
procedure X11AllowEvents(AConn: TX11Connection; AMode: Byte; ATime: UInt32 = X11_CURRENT_TIME);
procedure X11ChangeSaveSet(AConn: TX11Connection; AMode: Byte; AWindow: UInt32);
procedure X11SetSelectionOwner(AConn: TX11Connection; AOwner, ASelection: UInt32; ATime: UInt32 = X11_CURRENT_TIME);
function X11GetSelectionOwnerSync(AConn: TX11Connection; ASelection: UInt32): UInt32;
procedure X11ConvertSelection(AConn: TX11Connection; ARequestor, ASelection, ATarget, AProp: UInt32;
  ATime: UInt32 = X11_CURRENT_TIME);

function X11OpenFont(AConn: TX11Connection; const AName: string): UInt32;
procedure X11CloseFont(AConn: TX11Connection; AFont: UInt32);
function X11CreateGlyphCursor(AConn: TX11Connection; ASrcFont, AMaskFont: UInt32;
  ASrcChar, AMaskChar, AFgR, AFgG, AFgB, ABgR, ABgG, ABgB: UInt16): UInt32;
procedure X11FreeCursor(AConn: TX11Connection; ACursor: UInt32);

function X11GetKeyboardMappingSync(AConn: TX11Connection; AFirstKeyCode, ACount: Byte;
  out ASymsPerKeycode: Byte): TX11UInt32Array;
function X11GetModifierMappingSync(AConn: TX11Connection; out AKeyCodesPerMod: Byte): TBytes;

procedure X11WarpPointer(AConn: TX11Connection; ASrcWin, ADstWin: UInt32;
  ASrcX, ASrcY: Int16; ASrcW, ASrcH: UInt16; ADstX, ADstY: Int16);
procedure X11SendEvent32(AConn: TX11Connection; ADstWindow: UInt32; APropagate: Boolean;
  AEventMask: UInt32; const ARaw32: Pointer);

function X11PutImageZPixmap(AConn: TX11Connection; ADrawable, AGC: UInt32; ADepth: Byte;
  AWidth, AHeight: Int32; ADstX, ADstY: Int16; APixels: Pointer): Boolean;
function X11GetImageZPixmap(AConn: TX11Connection; ADrawable: UInt32;
  AX, AY: Int16; AWidth, AHeight: UInt16; APlaneMask: UInt32; out APixels: TBytes): Boolean;

function X11QueryShmExtension(AConn: TX11Connection): TX11ShmInfo;
function X11CreateShmSurface(AConn: TX11Connection; const AShm: TX11ShmInfo;
  AWidth, AHeight: Int32; out ASurface: TX11ShmSurface): Boolean;
procedure X11DestroyShmSurface(AConn: TX11Connection; const AShm: TX11ShmInfo;
  var ASurface: TX11ShmSurface);
function X11ShmPutImage(AConn: TX11Connection; const AShm: TX11ShmInfo;
  ADrawable, AGC: UInt32; ADepth: Byte; const ASurface: TX11ShmSurface;
  ASrcX, ASrcY, AWidth, AHeight: UInt16; ADstX, ADstY: Int16; ASendEvent: Boolean = False): Boolean;

function X11DecodeEvent(const AShm: TX11ShmInfo; const ARaw: TBytes): TX11Event;
function X11PollEvent(AConn: TX11Connection; const AShm: TX11ShmInfo; out AEvent: TX11Event): Boolean;
function X11WaitEvent(AConn: TX11Connection; const AShm: TX11ShmInfo; out AEvent: TX11Event;
  ATimeoutMs: Int32 = -1): Boolean;

implementation

const
  X11_OP_CREATE_WINDOW         = 1;
  X11_OP_CHANGE_WIN_ATTRS      = 2;
  X11_OP_GET_WIN_ATTRS         = 3;
  X11_OP_DESTROY_WINDOW        = 4;
  X11_OP_CHANGE_SAVE_SET       = 6;
  X11_OP_REPARENT_WINDOW       = 7;
  X11_OP_MAP_WINDOW            = 8;
  X11_OP_UNMAP_WINDOW          = 10;
  X11_OP_CONFIGURE_WINDOW      = 12;
  X11_OP_GET_GEOMETRY          = 14;
  X11_OP_QUERY_TREE            = 15;
  X11_OP_INTERN_ATOM           = 16;
  X11_OP_GET_ATOM_NAME         = 17;
  X11_OP_CHANGE_PROPERTY       = 18;
  X11_OP_DELETE_PROPERTY       = 19;
  X11_OP_GET_PROPERTY          = 20;
  X11_OP_SET_SELECTION_OWNER   = 22;
  X11_OP_GET_SELECTION_OWNER   = 23;
  X11_OP_CONVERT_SELECTION     = 24;
  X11_OP_SEND_EVENT            = 25;
  X11_OP_GRAB_POINTER          = 26;
  X11_OP_UNGRAB_POINTER        = 27;
  X11_OP_GRAB_BUTTON           = 28;
  X11_OP_UNGRAB_BUTTON         = 29;
  X11_OP_GRAB_KEYBOARD         = 31;
  X11_OP_UNGRAB_KEYBOARD       = 32;
  X11_OP_GRAB_KEY              = 33;
  X11_OP_UNGRAB_KEY            = 34;
  X11_OP_ALLOW_EVENTS          = 35;
  X11_OP_QUERY_POINTER         = 38;
  X11_OP_TRANSLATE_COORDS      = 40;
  X11_OP_WARP_POINTER          = 41;
  X11_OP_SET_INPUT_FOCUS       = 42;
  X11_OP_OPEN_FONT             = 45;
  X11_OP_CLOSE_FONT            = 46;
  X11_OP_CREATE_PIXMAP         = 53;
  X11_OP_FREE_PIXMAP           = 54;
  X11_OP_CREATE_GC             = 55;
  X11_OP_CHANGE_GC             = 56;
  X11_OP_SET_CLIP_RECTANGLES   = 59;
  X11_OP_FREE_GC               = 60;
  X11_OP_CLEAR_AREA            = 61;
  X11_OP_PUT_IMAGE             = 72;
  X11_OP_GET_IMAGE             = 73;
  X11_OP_CREATE_COLORMAP       = 78;
  X11_OP_FREE_COLORMAP         = 79;
  X11_OP_CREATE_GLYPH_CURSOR   = 94;
  X11_OP_FREE_CURSOR           = 95;
  X11_OP_GET_KEYBOARD_MAPPING  = 101;
  X11_OP_KILL_CLIENT           = 113;
  X11_OP_GET_MODIFIER_MAPPING  = 119;

  SHM_OP_QUERY_VERSION = 0;
  SHM_OP_DETACH        = 2;
  SHM_OP_PUT_IMAGE     = 3;
  SHM_OP_ATTACH_FD     = 6;

function X11InternAtomAsync(AConn: TX11Connection; const AName: string; AOnlyIfExists: Boolean): TX11Cookie;
var
  W: TX11PacketWriter;
  Detail: Byte;
begin
  Result := 0;
  if AConn = nil then Exit;
  if AOnlyIfExists then Detail := 1 else Detail := 0;
  W.Reset(64);
  W.WriteU16(UInt16(Length(AName)));
  W.WriteU16(0);
  W.WriteStr(AName);
  W.Pad4();
  AConn.SendRequest(X11_OP_INTERN_ATOM, Detail, @W.Buf[0], W.Len, xrkReply, Result);
end;

function X11InternAtomAwait(AConn: TX11Connection; ACookie: TX11Cookie): UInt32;
var
  Reply: TBytes;
  Err: TX11RawError;
begin
  Result := 0;
  if (AConn = nil) or (ACookie = 0) then Exit;
  if AConn.AwaitReply(ACookie, Reply, Err) and (Length(Reply) >= 12) then
    Result := ReadU32LE(Reply, 8);
end;

function X11InternAtomsBatch(AConn: TX11Connection; const ANames: array of string): TX11UInt32Array;
var
  Cookies: array of TX11Cookie;
  I: Int32;
begin
  SetLength(Result, Length(ANames));
  if (AConn = nil) or (Length(ANames) = 0) then Exit;

  SetLength(Cookies, Length(ANames));
  for I := 0 to High(ANames) do
    Cookies[I] := X11InternAtomAsync(AConn, ANames[I], False);

  AConn.Flush();
  for I := 0 to High(ANames) do
    Result[I] := X11InternAtomAwait(AConn, Cookies[I]);
end;

function X11GetAtomNameSync(AConn: TX11Connection; AAtom: UInt32): string;
var
  W: TX11PacketWriter;
  Cookie: TX11Cookie;
  Reply: TBytes;
  Err: TX11RawError;
  NameLen: Int32;
begin
  Result := '';
  if (AConn = nil) or (AAtom = 0) then Exit;
  W.Reset(8);
  W.WriteU32(AAtom);
  if AConn.SendRequest(X11_OP_GET_ATOM_NAME, 0, @W.Buf[0], W.Len, xrkReply, Cookie) and
     AConn.AwaitReply(Cookie, Reply, Err) and (Length(Reply) >= 32) then
  begin
    NameLen := Int32(ReadU16LE(Reply, 8));
    if 32 + NameLen <= Length(Reply) then
      Result := ReadStrBytes(Reply, 32, NameLen);
  end;
end;

function X11CreateWindowFull(AConn: TX11Connection; ADepth: Byte; AParent: UInt32;
  AX, AY: Int16; AWidth, AHeight, ABorderWidth, AWindowClass: UInt16;
  AVisual: UInt32; AValueMask: UInt32; const AValues: array of UInt32): UInt32;
var
  W: TX11PacketWriter;
  I: Int32;
begin
  Result := 0;
  if AConn = nil then Exit;
  Result := AConn.GenerateId();

  W.Reset(64 + Length(AValues) * 4);
  W.WriteU32(Result);
  W.WriteU32(AParent);
  W.WriteI16(AX);
  W.WriteI16(AY);
  W.WriteU16(AWidth);
  W.WriteU16(AHeight);
  W.WriteU16(ABorderWidth);
  W.WriteU16(AWindowClass);
  W.WriteU32(AVisual);
  W.WriteU32(AValueMask);
  for I := 0 to High(AValues) do
    W.WriteU32(AValues[I]);

  AConn.SendVoid(X11_OP_CREATE_WINDOW, ADepth, @W.Buf[0], W.Len);
end;

function X11CreateSimpleWindow(AConn: TX11Connection; AParent: UInt32;
  AX, AY: Int16; AWidth, AHeight: UInt16; ABackPixel, AEventMask: UInt32): UInt32;
var
  Vals: array[0..1] of UInt32;
begin
  Vals[0] := ABackPixel;
  Vals[1] := AEventMask;
  Result := X11CreateWindowFull(
    AConn, 0, AParent, AX, AY, AWidth, AHeight, 0,
    X11_WINDOW_CLASS_INPUT_OUTPUT, 0,
    X11_CW_BACK_PIXEL or X11_CW_EVENT_MASK, Vals);
end;

procedure X11ChangeWindowAttributes(AConn: TX11Connection; AWindow, AValueMask: UInt32;
  const AValues: array of UInt32);
var
  W: TX11PacketWriter;
  I: Int32;
begin
  if AConn = nil then Exit;
  W.Reset(16 + Length(AValues) * 4);
  W.WriteU32(AWindow);
  W.WriteU32(AValueMask);
  for I := 0 to High(AValues) do
    W.WriteU32(AValues[I]);
  AConn.SendVoid(X11_OP_CHANGE_WIN_ATTRS, 0, @W.Buf[0], W.Len);
end;

function X11ChangeWindowAttributesChecked(AConn: TX11Connection; AWindow, AValueMask: UInt32;
  const AValues: array of UInt32; out AErr: TX11RawError): Boolean;
var
  W: TX11PacketWriter;
  Cookie: TX11Cookie;
  I: Int32;
begin
  FillByte(AErr, SizeOf(AErr), 0);
  if AConn = nil then Exit(False);
  W.Reset(16 + Length(AValues) * 4);
  W.WriteU32(AWindow);
  W.WriteU32(AValueMask);
  for I := 0 to High(AValues) do
    W.WriteU32(AValues[I]);
  Result := AConn.SendRequest(X11_OP_CHANGE_WIN_ATTRS, 0, @W.Buf[0], W.Len, xrkCheckedVoid, Cookie) and
            AConn.CheckRequest(Cookie, AErr);
end;

procedure X11KillClient(AConn: TX11Connection; AResource: UInt32);
var
  W: TX11PacketWriter;
begin
  if AConn = nil then Exit;
  W.Reset(8);
  W.WriteU32(AResource);
  AConn.SendVoid(X11_OP_KILL_CLIENT, 0, @W.Buf[0], W.Len);
end;

procedure X11ConfigureWindow(AConn: TX11Connection; AWindow: UInt32; AValueMask: UInt16;
  const AValues: array of UInt32);
var
  W: TX11PacketWriter;
  I: Int32;
begin
  if AConn = nil then Exit;
  W.Reset(16 + Length(AValues) * 4);
  W.WriteU32(AWindow);
  W.WriteU16(AValueMask);
  W.WriteU16(0);
  for I := 0 to High(AValues) do
    W.WriteU32(AValues[I]);
  AConn.SendVoid(X11_OP_CONFIGURE_WINDOW, 0, @W.Buf[0], W.Len);
end;

procedure X11MapWindow(AConn: TX11Connection; AWindow: UInt32);
var
  W: TX11PacketWriter;
begin
  if AConn = nil then Exit;
  W.Reset(8);
  W.WriteU32(AWindow);
  AConn.SendVoid(X11_OP_MAP_WINDOW, 0, @W.Buf[0], W.Len);
end;

procedure X11UnmapWindow(AConn: TX11Connection; AWindow: UInt32);
var
  W: TX11PacketWriter;
begin
  if AConn = nil then Exit;
  W.Reset(8);
  W.WriteU32(AWindow);
  AConn.SendVoid(X11_OP_UNMAP_WINDOW, 0, @W.Buf[0], W.Len);
end;

procedure X11ReparentWindow(AConn: TX11Connection; AWindow, AParent: UInt32; AX, AY: Int16);
var
  W: TX11PacketWriter;
begin
  if AConn = nil then Exit;
  W.Reset(16);
  W.WriteU32(AWindow);
  W.WriteU32(AParent);
  W.WriteI16(AX);
  W.WriteI16(AY);
  AConn.SendVoid(X11_OP_REPARENT_WINDOW, 0, @W.Buf[0], W.Len);
end;

procedure X11DestroyWindow(AConn: TX11Connection; AWindow: UInt32);
var
  W: TX11PacketWriter;
begin
  if AConn = nil then Exit;
  W.Reset(8);
  W.WriteU32(AWindow);
  AConn.SendVoid(X11_OP_DESTROY_WINDOW, 0, @W.Buf[0], W.Len);
end;

procedure X11ClearArea(AConn: TX11Connection; AWindow: UInt32; AX, AY: Int16; AWidth, AHeight: UInt16;
  AExposures: Boolean);
var
  W: TX11PacketWriter;
  ExpByte: Byte;
begin
  if AConn = nil then Exit;
  if AExposures then ExpByte := 1 else ExpByte := 0;
  W.Reset(16);
  W.WriteU32(AWindow);
  W.WriteI16(AX);
  W.WriteI16(AY);
  W.WriteU16(AWidth);
  W.WriteU16(AHeight);
  AConn.SendVoid(X11_OP_CLEAR_AREA, ExpByte, @W.Buf[0], W.Len);
end;

function X11CreatePixmap(AConn: TX11Connection; ADrawable: UInt32; ADepth: Byte; AWidth, AHeight: UInt16): UInt32;
var
  W: TX11PacketWriter;
begin
  Result := 0;
  if AConn = nil then Exit;
  Result := AConn.GenerateId();
  W.Reset(16);
  W.WriteU32(Result);
  W.WriteU32(ADrawable);
  W.WriteU16(AWidth);
  W.WriteU16(AHeight);
  AConn.SendVoid(X11_OP_CREATE_PIXMAP, ADepth, @W.Buf[0], W.Len);
end;

procedure X11FreePixmap(AConn: TX11Connection; APixmap: UInt32);
var
  W: TX11PacketWriter;
begin
  if AConn = nil then Exit;
  W.Reset(8);
  W.WriteU32(APixmap);
  AConn.SendVoid(X11_OP_FREE_PIXMAP, 0, @W.Buf[0], W.Len);
end;

function X11CreateGC(AConn: TX11Connection; ADrawable: UInt32; AValueMask: UInt32): UInt32;
var
  W: TX11PacketWriter;
begin
  Result := 0;
  if AConn = nil then Exit;
  Result := AConn.GenerateId();
  W.Reset(16);
  W.WriteU32(Result);
  W.WriteU32(ADrawable);
  W.WriteU32(AValueMask);
  AConn.SendVoid(X11_OP_CREATE_GC, 0, @W.Buf[0], W.Len);
end;

function X11CreateGCFull(AConn: TX11Connection; ADrawable, AValueMask: UInt32; const AValues: array of UInt32): UInt32;
var
  W: TX11PacketWriter;
  I: Int32;
begin
  Result := 0;
  if AConn = nil then Exit;
  Result := AConn.GenerateId();
  W.Reset(16 + Length(AValues) * 4);
  W.WriteU32(Result);
  W.WriteU32(ADrawable);
  W.WriteU32(AValueMask);
  for I := 0 to High(AValues) do
    W.WriteU32(AValues[I]);
  AConn.SendVoid(X11_OP_CREATE_GC, 0, @W.Buf[0], W.Len);
end;

procedure X11ChangeGC(AConn: TX11Connection; AGC, AValueMask: UInt32; const AValues: array of UInt32);
var
  W: TX11PacketWriter;
  I: Int32;
begin
  if AConn = nil then Exit;
  W.Reset(16 + Length(AValues) * 4);
  W.WriteU32(AGC);
  W.WriteU32(AValueMask);
  for I := 0 to High(AValues) do
    W.WriteU32(AValues[I]);
  AConn.SendVoid(X11_OP_CHANGE_GC, 0, @W.Buf[0], W.Len);
end;

procedure X11SetClipRectangles(AConn: TX11Connection; AGC: UInt32; AXOrigin, AYOrigin: Int16;
  const ARects: array of TX11Rect; AOrdering: Byte);
var
  W: TX11PacketWriter;
  I: Int32;
begin
  if AConn = nil then Exit;
  W.Reset(16 + Length(ARects) * 8);
  W.WriteU32(AGC);
  W.WriteI16(AXOrigin);
  W.WriteI16(AYOrigin);
  for I := 0 to High(ARects) do
  begin
    W.WriteI16(ARects[I].X);
    W.WriteI16(ARects[I].Y);
    W.WriteU16(ARects[I].Width);
    W.WriteU16(ARects[I].Height);
  end;
  AConn.SendVoid(X11_OP_SET_CLIP_RECTANGLES, AOrdering, @W.Buf[0], W.Len);
end;

procedure X11FreeGC(AConn: TX11Connection; AGC: UInt32);
var
  W: TX11PacketWriter;
begin
  if AConn = nil then Exit;
  W.Reset(8);
  W.WriteU32(AGC);
  AConn.SendVoid(X11_OP_FREE_GC, 0, @W.Buf[0], W.Len);
end;

function X11CreateColormap(AConn: TX11Connection; AWindow, AVisual: UInt32; AAllocAll: Boolean): UInt32;
var
  W: TX11PacketWriter;
  AllocFlag: Byte;
begin
  Result := 0;
  if AConn = nil then Exit;
  if AAllocAll then AllocFlag := 1 else AllocFlag := 0;
  Result := AConn.GenerateId();
  W.Reset(16);
  W.WriteU32(Result);
  W.WriteU32(AWindow);
  W.WriteU32(AVisual);
  AConn.SendVoid(X11_OP_CREATE_COLORMAP, AllocFlag, @W.Buf[0], W.Len);
end;

procedure X11FreeColormap(AConn: TX11Connection; AColormap: UInt32);
var
  W: TX11PacketWriter;
begin
  if AConn = nil then Exit;
  W.Reset(8);
  W.WriteU32(AColormap);
  AConn.SendVoid(X11_OP_FREE_COLORMAP, 0, @W.Buf[0], W.Len);
end;

procedure X11ChangeProperty(AConn: TX11Connection; AWindow, AProp, AType: UInt32;
  AFormat: Byte; const AData: Pointer; AElementCount: UInt32; AMode: Byte);
var
  W: TX11PacketWriter;
  ByteLen: Int32;
begin
  if (AConn = nil) or (AProp = 0) then Exit;
  ByteLen := Int32(AElementCount) * (AFormat div 8);
  W.Reset(32 + ByteLen);
  W.WriteU32(AWindow);
  W.WriteU32(AProp);
  W.WriteU32(AType);
  W.WriteU8(AFormat);
  W.WriteU8(0);
  W.WriteU16(0);
  W.WriteU32(AElementCount);
  if (ByteLen > 0) and (AData <> nil) then
    W.WriteBytes(AData, ByteLen);
  W.Pad4();
  AConn.SendVoid(X11_OP_CHANGE_PROPERTY, AMode, @W.Buf[0], W.Len);
end;

procedure X11DeleteProperty(AConn: TX11Connection; AWindow, AProp: UInt32);
var
  W: TX11PacketWriter;
begin
  if (AConn = nil) or (AProp = 0) then Exit;
  W.Reset(12);
  W.WriteU32(AWindow);
  W.WriteU32(AProp);
  AConn.SendVoid(X11_OP_DELETE_PROPERTY, 0, @W.Buf[0], W.Len);
end;

function X11GetPropertySync(AConn: TX11Connection; AWindow, AProp, AReqType: UInt32;
  out AOut: TX11PropertyData; ADelete: Boolean): Boolean;
var
  W: TX11PacketWriter;
  Cookie: TX11Cookie;
  Reply: TBytes;
  Err: TX11RawError;
  Offset4, BytesAfter, ChunkBytes: UInt32;
  DelFlag: Byte;
  OldLen: Int32;
begin
  Result := False;
  AOut.PropType := 0;
  AOut.Format := 0;
  AOut.ValueCount := 0;
  SetLength(AOut.Data, 0);
  if (AConn = nil) or (AProp = 0) then Exit;

  Offset4 := 0;
  while True do
  begin
    W.Reset(24);
    W.WriteU32(AWindow);
    W.WriteU32(AProp);
    W.WriteU32(AReqType);
    W.WriteU32(Offset4);
    W.WriteU32(65536); // 256 KiB chunk in 4-byte units

    if ADelete then DelFlag := 1 else DelFlag := 0;
    if not AConn.SendRequest(X11_OP_GET_PROPERTY, DelFlag, @W.Buf[0], W.Len, xrkReply, Cookie) then
      Exit(False);
    if not AConn.AwaitReply(Cookie, Reply, Err) then
      Exit(False);
    if Length(Reply) < 32 then Exit(False);

    AOut.Format     := Reply[1];
    AOut.PropType   := ReadU32LE(Reply, 8);
    BytesAfter      := ReadU32LE(Reply, 12);
    ChunkBytes      := ReadU32LE(Reply, 16) * UInt32(AOut.Format div 8);
    if ChunkBytes = 0 then
      ChunkBytes := 0
    else if Int32(32 + ChunkBytes) > Length(Reply) then
      ChunkBytes := UInt32(Length(Reply) - 32);

    if ChunkBytes > 0 then
    begin
      OldLen := Length(AOut.Data);
      SetLength(AOut.Data, OldLen + Int32(ChunkBytes));
      Move(Reply[32], AOut.Data[OldLen], Int32(ChunkBytes));
      Inc(Offset4, (ChunkBytes + 3) div 4);
    end;

    if (BytesAfter = 0) or (ChunkBytes = 0) then Break;
  end;

  if AOut.Format >= 8 then
    AOut.ValueCount := UInt32(Length(AOut.Data) div (AOut.Format div 8));
  Result := (AOut.PropType <> 0);
end;

function X11GetPropertyString(AConn: TX11Connection; AWindow, AProp, AReqType: UInt32): string;
var
  Prop: TX11PropertyData;
begin
  Result := '';
  if X11GetPropertySync(AConn, AWindow, AProp, AReqType, Prop, False) and
     (Prop.Format = 8) and (Length(Prop.Data) > 0) then
    Result := ReadStrBytes(Prop.Data, 0, Length(Prop.Data));
end;

procedure X11SetWindowTitleUTF8(AConn: TX11Connection; AWindow, ANetWmNameAtom, AUtf8Atom: UInt32;
  const ATitle: string);
begin
  if (ANetWmNameAtom <> 0) and (AUtf8Atom <> 0) then
  begin
    if Length(ATitle) > 0 then
      X11ChangeProperty(AConn, AWindow, ANetWmNameAtom, AUtf8Atom, 8, PByte(PChar(ATitle)), UInt32(Length(ATitle)))
    else
      X11ChangeProperty(AConn, AWindow, ANetWmNameAtom, AUtf8Atom, 8, nil, 0);
  end;
end;

procedure X11SetWMProtocols(AConn: TX11Connection; AWindow, AWmProtocolsAtom, AAtom: UInt32);
var
  Val: UInt32;
begin
  Val := AAtom;
  if (AWmProtocolsAtom <> 0) and (AAtom <> 0) then
    X11ChangeProperty(AConn, AWindow, AWmProtocolsAtom, X11_ATOM_ATOM, 32, @Val, 1);
end;

function X11GetGeometrySync(AConn: TX11Connection; ADrawable: UInt32; out AGeom: TX11Geometry): Boolean;
var
  W: TX11PacketWriter;
  Cookie: TX11Cookie;
  Reply: TBytes;
  Err: TX11RawError;
begin
  Result := False;
  FillByte(AGeom, SizeOf(AGeom), 0);
  if AConn = nil then Exit;

  W.Reset(8);
  W.WriteU32(ADrawable);
  if not AConn.SendRequest(X11_OP_GET_GEOMETRY, 0, @W.Buf[0], W.Len, xrkReply, Cookie) then
    Exit;
  if not AConn.AwaitReply(Cookie, Reply, Err) then
    Exit;
  if Length(Reply) < 24 then Exit;

  AGeom.Depth       := Reply[1];
  AGeom.Root        := ReadU32LE(Reply, 8);
  AGeom.X           := ReadI16LE(Reply, 12);
  AGeom.Y           := ReadI16LE(Reply, 14);
  AGeom.Width       := ReadU16LE(Reply, 16);
  AGeom.Height      := ReadU16LE(Reply, 18);
  AGeom.BorderWidth := ReadU16LE(Reply, 20);
  Result := True;
end;

function X11GetWindowAttributesSync(AConn: TX11Connection; AWindow: UInt32; out AAttr: TX11WindowAttributes): Boolean;
var
  W: TX11PacketWriter;
  Cookie: TX11Cookie;
  Reply: TBytes;
  Err: TX11RawError;
begin
  Result := False;
  FillByte(AAttr, SizeOf(AAttr), 0);
  if AConn = nil then Exit;

  W.Reset(8);
  W.WriteU32(AWindow);
  if not AConn.SendRequest(X11_OP_GET_WIN_ATTRS, 0, @W.Buf[0], W.Len, xrkReply, Cookie) then
    Exit;
  if not AConn.AwaitReply(Cookie, Reply, Err) then
    Exit;
  if Length(Reply) < 44 then Exit;

  AAttr.Visual           := ReadU32LE(Reply, 8);
  AAttr.WindowClass      := ReadU16LE(Reply, 12);
  AAttr.MapState         := Reply[26];
  AAttr.OverrideRedirect := Reply[27] <> 0;
  AAttr.Colormap         := ReadU32LE(Reply, 28);
  AAttr.AllEventMasks    := ReadU32LE(Reply, 36);
  AAttr.YourEventMask    := ReadU32LE(Reply, 40);
  Result := True;
end;

function X11QueryTreeSync(AConn: TX11Connection; AWindow: UInt32; out ATree: TX11QueryTreeResult): Boolean;
var
  W: TX11PacketWriter;
  Cookie: TX11Cookie;
  Reply: TBytes;
  Err: TX11RawError;
  ChildCnt, I: Int32;
begin
  Result := False;
  ATree.Root := 0;
  ATree.Parent := 0;
  SetLength(ATree.Children, 0);
  if AConn = nil then Exit;

  W.Reset(8);
  W.WriteU32(AWindow);
  if not AConn.SendRequest(X11_OP_QUERY_TREE, 0, @W.Buf[0], W.Len, xrkReply, Cookie) then
    Exit;
  if not AConn.AwaitReply(Cookie, Reply, Err) then
    Exit;
  if Length(Reply) < 32 then Exit;

  ATree.Root := ReadU32LE(Reply, 8);
  ATree.Parent := ReadU32LE(Reply, 12);
  ChildCnt := Int32(ReadU16LE(Reply, 16));
  if 32 + ChildCnt * 4 > Length(Reply) then
    ChildCnt := (Length(Reply) - 32) div 4;
  SetLength(ATree.Children, ChildCnt);
  for I := 0 to ChildCnt - 1 do
    ATree.Children[I] := ReadU32LE(Reply, 32 + I * 4);
  Result := True;
end;

function X11QueryPointerSync(AConn: TX11Connection; AWindow: UInt32; out APtr: TX11PointerQuery): Boolean;
var
  W: TX11PacketWriter;
  Cookie: TX11Cookie;
  Reply: TBytes;
  Err: TX11RawError;
begin
  Result := False;
  FillByte(APtr, SizeOf(APtr), 0);
  if AConn = nil then Exit;
  W.Reset(8);
  W.WriteU32(AWindow);
  if not AConn.SendRequest(X11_OP_QUERY_POINTER, 0, @W.Buf[0], W.Len, xrkReply, Cookie) then Exit;
  if not AConn.AwaitReply(Cookie, Reply, Err) then Exit;
  if Length(Reply) < 26 then Exit;
  APtr.SameScreen := Reply[1] <> 0;
  APtr.Root       := ReadU32LE(Reply, 8);
  APtr.Child      := ReadU32LE(Reply, 12);
  APtr.RootX      := ReadI16LE(Reply, 16);
  APtr.RootY      := ReadI16LE(Reply, 18);
  APtr.WinX       := ReadI16LE(Reply, 20);
  APtr.WinY       := ReadI16LE(Reply, 22);
  APtr.Mask       := ReadU16LE(Reply, 24);
  Result := True;
end;

function X11TranslateCoordinatesSync(AConn: TX11Connection; ASrcWin, ADstWin: UInt32;
  ASrcX, ASrcY: Int16; out ADstX, ADstY: Int16; out AChild: UInt32): Boolean;
var
  W: TX11PacketWriter;
  Cookie: TX11Cookie;
  Reply: TBytes;
  Err: TX11RawError;
begin
  Result := False;
  ADstX := 0;
  ADstY := 0;
  AChild := 0;
  if AConn = nil then Exit;
  W.Reset(16);
  W.WriteU32(ASrcWin);
  W.WriteU32(ADstWin);
  W.WriteI16(ASrcX);
  W.WriteI16(ASrcY);
  if not AConn.SendRequest(X11_OP_TRANSLATE_COORDS, 0, @W.Buf[0], W.Len, xrkReply, Cookie) then Exit;
  if not AConn.AwaitReply(Cookie, Reply, Err) then Exit;
  if Length(Reply) < 16 then Exit;
  Result := Reply[1] <> 0;
  AChild := ReadU32LE(Reply, 8);
  ADstX  := ReadI16LE(Reply, 12);
  ADstY  := ReadI16LE(Reply, 14);
end;

procedure X11SetInputFocus(AConn: TX11Connection; AFocus: UInt32; ARevertTo: Byte; ATime: UInt32);
var
  W: TX11PacketWriter;
begin
  if AConn = nil then Exit;
  W.Reset(12);
  W.WriteU32(AFocus);
  W.WriteU32(ATime);
  AConn.SendVoid(X11_OP_SET_INPUT_FOCUS, ARevertTo, @W.Buf[0], W.Len);
end;

function X11GetInputFocusSync(AConn: TX11Connection; out ARevertTo: Byte): UInt32;
var
  Cookie: TX11Cookie;
  Reply: TBytes;
  Err: TX11RawError;
begin
  Result := 0;
  ARevertTo := 0;
  if AConn = nil then Exit;
  if AConn.SendRequest(43, 0, nil, 0, xrkReply, Cookie) and
     AConn.AwaitReply(Cookie, Reply, Err) and (Length(Reply) >= 12) then
  begin
    ARevertTo := Reply[1];
    Result := ReadU32LE(Reply, 8);
  end;
end;

function X11GrabPointerSync(AConn: TX11Connection; AGrabWin: UInt32; AOwnerEvents: Boolean;
  AEventMask: UInt16; APointerMode, AKeyboardMode: Byte; AConfineTo, ACursor, ATime: UInt32): Byte;
var
  W: TX11PacketWriter;
  Cookie: TX11Cookie;
  Reply: TBytes;
  Err: TX11RawError;
  OwnByte: Byte;
begin
  Result := 255;
  if AConn = nil then Exit;
  if AOwnerEvents then OwnByte := 1 else OwnByte := 0;
  W.Reset(24);
  W.WriteU32(AGrabWin);
  W.WriteU16(AEventMask);
  W.WriteU8(APointerMode);
  W.WriteU8(AKeyboardMode);
  W.WriteU32(AConfineTo);
  W.WriteU32(ACursor);
  W.WriteU32(ATime);
  if AConn.SendRequest(X11_OP_GRAB_POINTER, OwnByte, @W.Buf[0], W.Len, xrkReply, Cookie) and
     AConn.AwaitReply(Cookie, Reply, Err) and (Length(Reply) >= 2) then
    Result := Reply[1];
end;

procedure X11UngrabPointer(AConn: TX11Connection; ATime: UInt32);
var
  W: TX11PacketWriter;
begin
  if AConn = nil then Exit;
  W.Reset(8);
  W.WriteU32(ATime);
  AConn.SendVoid(X11_OP_UNGRAB_POINTER, 0, @W.Buf[0], W.Len);
end;

function X11GrabKeyboardSync(AConn: TX11Connection; AGrabWin: UInt32; AOwnerEvents: Boolean;
  ATime: UInt32; APointerMode, AKeyboardMode: Byte): Byte;
var
  W: TX11PacketWriter;
  Cookie: TX11Cookie;
  Reply: TBytes;
  Err: TX11RawError;
  OwnByte: Byte;
begin
  Result := 255;
  if AConn = nil then Exit;
  if AOwnerEvents then OwnByte := 1 else OwnByte := 0;
  W.Reset(16);
  W.WriteU32(AGrabWin);
  W.WriteU32(ATime);
  W.WriteU8(APointerMode);
  W.WriteU8(AKeyboardMode);
  W.WriteU16(0);
  if AConn.SendRequest(X11_OP_GRAB_KEYBOARD, OwnByte, @W.Buf[0], W.Len, xrkReply, Cookie) and
     AConn.AwaitReply(Cookie, Reply, Err) and (Length(Reply) >= 2) then
    Result := Reply[1];
end;

procedure X11UngrabKeyboard(AConn: TX11Connection; ATime: UInt32);
var
  W: TX11PacketWriter;
begin
  if AConn = nil then Exit;
  W.Reset(8);
  W.WriteU32(ATime);
  AConn.SendVoid(X11_OP_UNGRAB_KEYBOARD, 0, @W.Buf[0], W.Len);
end;

procedure X11GrabButton(AConn: TX11Connection; AGrabWin: UInt32; AOwnerEvents: Boolean;
  AEventMask: UInt16; APointerMode, AKeyboardMode: Byte; AConfineTo, ACursor: UInt32;
  AButton: Byte; AModifiers: UInt16);
var
  W: TX11PacketWriter;
  OwnByte: Byte;
begin
  if AConn = nil then Exit;
  if AOwnerEvents then OwnByte := 1 else OwnByte := 0;
  W.Reset(24);
  W.WriteU32(AGrabWin);
  W.WriteU16(AEventMask);
  W.WriteU8(APointerMode);
  W.WriteU8(AKeyboardMode);
  W.WriteU32(AConfineTo);
  W.WriteU32(ACursor);
  W.WriteU8(AButton);
  W.WriteU8(0);
  W.WriteU16(AModifiers);
  AConn.SendVoid(X11_OP_GRAB_BUTTON, OwnByte, @W.Buf[0], W.Len);
end;

procedure X11UngrabButton(AConn: TX11Connection; AButton: Byte; AGrabWin: UInt32; AModifiers: UInt16);
var
  W: TX11PacketWriter;
begin
  if AConn = nil then Exit;
  W.Reset(12);
  W.WriteU32(AGrabWin);
  W.WriteU16(AModifiers);
  W.WriteU16(0);
  AConn.SendVoid(X11_OP_UNGRAB_BUTTON, AButton, @W.Buf[0], W.Len);
end;

procedure X11GrabKey(AConn: TX11Connection; AGrabWin: UInt32; AOwnerEvents: Boolean;
  AModifiers: UInt16; AKey: Byte; APointerMode, AKeyboardMode: Byte);
var
  W: TX11PacketWriter;
  OwnByte: Byte;
begin
  if AConn = nil then Exit;
  if AOwnerEvents then OwnByte := 1 else OwnByte := 0;
  W.Reset(16);
  W.WriteU32(AGrabWin);
  W.WriteU16(AModifiers);
  W.WriteU8(AKey);
  W.WriteU8(APointerMode);
  W.WriteU8(AKeyboardMode);
  W.WriteU8(0);
  W.WriteU16(0);
  AConn.SendVoid(X11_OP_GRAB_KEY, OwnByte, @W.Buf[0], W.Len);
end;

procedure X11UngrabKey(AConn: TX11Connection; AKey: Byte; AGrabWin: UInt32; AModifiers: UInt16);
var
  W: TX11PacketWriter;
begin
  if AConn = nil then Exit;
  W.Reset(12);
  W.WriteU32(AGrabWin);
  W.WriteU16(AModifiers);
  W.WriteU16(0);
  AConn.SendVoid(X11_OP_UNGRAB_KEY, AKey, @W.Buf[0], W.Len);
end;

procedure X11AllowEvents(AConn: TX11Connection; AMode: Byte; ATime: UInt32);
var
  W: TX11PacketWriter;
begin
  if AConn = nil then Exit;
  W.Reset(8);
  W.WriteU32(ATime);
  AConn.SendVoid(X11_OP_ALLOW_EVENTS, AMode, @W.Buf[0], W.Len);
end;

procedure X11ChangeSaveSet(AConn: TX11Connection; AMode: Byte; AWindow: UInt32);
var
  W: TX11PacketWriter;
begin
  if AConn = nil then Exit;
  W.Reset(8);
  W.WriteU32(AWindow);
  AConn.SendVoid(X11_OP_CHANGE_SAVE_SET, AMode, @W.Buf[0], W.Len);
end;

procedure X11SetSelectionOwner(AConn: TX11Connection; AOwner, ASelection: UInt32; ATime: UInt32);
var
  W: TX11PacketWriter;
begin
  if AConn = nil then Exit;
  W.Reset(16);
  W.WriteU32(AOwner);
  W.WriteU32(ASelection);
  W.WriteU32(ATime);
  AConn.SendVoid(X11_OP_SET_SELECTION_OWNER, 0, @W.Buf[0], W.Len);
end;

function X11GetSelectionOwnerSync(AConn: TX11Connection; ASelection: UInt32): UInt32;
var
  W: TX11PacketWriter;
  Cookie: TX11Cookie;
  Reply: TBytes;
  Err: TX11RawError;
begin
  Result := 0;
  if (AConn = nil) or (ASelection = 0) then Exit;
  W.Reset(8);
  W.WriteU32(ASelection);
  if AConn.SendRequest(X11_OP_GET_SELECTION_OWNER, 0, @W.Buf[0], W.Len, xrkReply, Cookie) and
     AConn.AwaitReply(Cookie, Reply, Err) and (Length(Reply) >= 12) then
    Result := ReadU32LE(Reply, 8);
end;

procedure X11ConvertSelection(AConn: TX11Connection; ARequestor, ASelection, ATarget, AProp: UInt32;
  ATime: UInt32);
var
  W: TX11PacketWriter;
begin
  if AConn = nil then Exit;
  W.Reset(24);
  W.WriteU32(ARequestor);
  W.WriteU32(ASelection);
  W.WriteU32(ATarget);
  W.WriteU32(AProp);
  W.WriteU32(ATime);
  AConn.SendVoid(X11_OP_CONVERT_SELECTION, 0, @W.Buf[0], W.Len);
end;

function X11OpenFont(AConn: TX11Connection; const AName: string): UInt32;
var
  W: TX11PacketWriter;
begin
  Result := 0;
  if (AConn = nil) or (AName = '') then Exit;
  Result := AConn.GenerateId();
  W.Reset(16 + Length(AName));
  W.WriteU32(Result);
  W.WriteU16(UInt16(Length(AName)));
  W.WriteU16(0);
  W.WriteStr(AName);
  W.Pad4();
  AConn.SendVoid(X11_OP_OPEN_FONT, 0, @W.Buf[0], W.Len);
end;

procedure X11CloseFont(AConn: TX11Connection; AFont: UInt32);
var
  W: TX11PacketWriter;
begin
  if (AConn = nil) or (AFont = 0) then Exit;
  W.Reset(8);
  W.WriteU32(AFont);
  AConn.SendVoid(X11_OP_CLOSE_FONT, 0, @W.Buf[0], W.Len);
end;

function X11CreateGlyphCursor(AConn: TX11Connection; ASrcFont, AMaskFont: UInt32;
  ASrcChar, AMaskChar, AFgR, AFgG, AFgB, ABgR, ABgG, ABgB: UInt16): UInt32;
var
  W: TX11PacketWriter;
begin
  Result := 0;
  if AConn = nil then Exit;
  Result := AConn.GenerateId();
  W.Reset(32);
  W.WriteU32(Result);
  W.WriteU32(ASrcFont);
  W.WriteU32(AMaskFont);
  W.WriteU16(ASrcChar);
  W.WriteU16(AMaskChar);
  W.WriteU16(AFgR);
  W.WriteU16(AFgG);
  W.WriteU16(AFgB);
  W.WriteU16(ABgR);
  W.WriteU16(ABgG);
  W.WriteU16(ABgB);
  AConn.SendVoid(X11_OP_CREATE_GLYPH_CURSOR, 0, @W.Buf[0], W.Len);
end;

procedure X11FreeCursor(AConn: TX11Connection; ACursor: UInt32);
var
  W: TX11PacketWriter;
begin
  if (AConn = nil) or (ACursor = 0) then Exit;
  W.Reset(8);
  W.WriteU32(ACursor);
  AConn.SendVoid(X11_OP_FREE_CURSOR, 0, @W.Buf[0], W.Len);
end;

function X11GetKeyboardMappingSync(AConn: TX11Connection; AFirstKeyCode, ACount: Byte;
  out ASymsPerKeycode: Byte): TX11UInt32Array;
var
  W: TX11PacketWriter;
  Cookie: TX11Cookie;
  Reply: TBytes;
  Err: TX11RawError;
  Count32, I: Int32;
begin
  SetLength(Result, 0);
  ASymsPerKeycode := 0;
  if (AConn = nil) or (ACount = 0) then Exit;
  W.Reset(8);
  W.WriteU8(AFirstKeyCode);
  W.WriteU8(ACount);
  W.WriteU16(0);
  if AConn.SendRequest(X11_OP_GET_KEYBOARD_MAPPING, 0, @W.Buf[0], W.Len, xrkReply, Cookie) and
     AConn.AwaitReply(Cookie, Reply, Err) and (Length(Reply) >= 32) then
  begin
    ASymsPerKeycode := Reply[1];
    Count32 := (Length(Reply) - 32) div 4;
    SetLength(Result, Count32);
    for I := 0 to Count32 - 1 do
      Result[I] := ReadU32LE(Reply, 32 + I * 4);
  end;
end;

function X11GetModifierMappingSync(AConn: TX11Connection; out AKeyCodesPerMod: Byte): TBytes;
var
  Cookie: TX11Cookie;
  Reply: TBytes;
  Err: TX11RawError;
  DataLen: Int32;
begin
  SetLength(Result, 0);
  AKeyCodesPerMod := 0;
  if AConn = nil then Exit;
  if AConn.SendRequest(X11_OP_GET_MODIFIER_MAPPING, 0, nil, 0, xrkReply, Cookie) and
     AConn.AwaitReply(Cookie, Reply, Err) and (Length(Reply) >= 32) then
  begin
    AKeyCodesPerMod := Reply[1];
    DataLen := Length(Reply) - 32;
    if DataLen > 0 then
    begin
      SetLength(Result, DataLen);
      Move(Reply[32], Result[0], DataLen);
    end;
  end;
end;

procedure X11WarpPointer(AConn: TX11Connection; ASrcWin, ADstWin: UInt32;
  ASrcX, ASrcY: Int16; ASrcW, ASrcH: UInt16; ADstX, ADstY: Int16);
var
  W: TX11PacketWriter;
begin
  if AConn = nil then Exit;
  W.Reset(24);
  W.WriteU32(ASrcWin);
  W.WriteU32(ADstWin);
  W.WriteI16(ASrcX);
  W.WriteI16(ASrcY);
  W.WriteU16(ASrcW);
  W.WriteU16(ASrcH);
  W.WriteI16(ADstX);
  W.WriteI16(ADstY);
  AConn.SendVoid(X11_OP_WARP_POINTER, 0, @W.Buf[0], W.Len);
end;

procedure X11SendEvent32(AConn: TX11Connection; ADstWindow: UInt32; APropagate: Boolean;
  AEventMask: UInt32; const ARaw32: Pointer);
var
  W: TX11PacketWriter;
  PropByte: Byte;
begin
  if (AConn = nil) or (ARaw32 = nil) then Exit;
  if APropagate then PropByte := 1 else PropByte := 0;
  W.Reset(44);
  W.WriteU32(ADstWindow);
  W.WriteU32(AEventMask);
  W.WriteBytes(ARaw32, 32);
  AConn.SendVoid(X11_OP_SEND_EVENT, PropByte, @W.Buf[0], W.Len);
end;

function X11PutImageZPixmap(AConn: TX11Connection; ADrawable, AGC: UInt32; ADepth: Byte;
  AWidth, AHeight: Int32; ADstX, ADstY: Int16; APixels: Pointer): Boolean;
var
  MaxPayloadBytes, RowBytes, RowsPerChunk, CurY, ChunkH: Int32;
  W: TX11PacketWriter;
begin
  Result := False;
  if (AConn = nil) or (APixels = nil) or (AWidth <= 0) or (AHeight <= 0) then Exit;

  RowBytes := AWidth * 4;
  MaxPayloadBytes := Int32(AConn.MaxRequestLen4) * 4 - 64;
  if MaxPayloadBytes < RowBytes then
    MaxPayloadBytes := RowBytes;

  RowsPerChunk := MaxPayloadBytes div RowBytes;
  if RowsPerChunk < 1 then RowsPerChunk := 1;
  if RowsPerChunk > AHeight then RowsPerChunk := AHeight;

  CurY := 0;
  while CurY < AHeight do
  begin
    ChunkH := AHeight - CurY;
    if ChunkH > RowsPerChunk then ChunkH := RowsPerChunk;

    W.Reset(24 + ChunkH * RowBytes);
    W.WriteU32(ADrawable);
    W.WriteU32(AGC);
    W.WriteU16(UInt16(AWidth));
    W.WriteU16(UInt16(ChunkH));
    W.WriteI16(ADstX);
    W.WriteI16(ADstY + Int16(CurY));
    W.WriteU8(0);
    W.WriteU8(ADepth);
    W.WriteU16(0);
    W.WriteBytes(PByte(APixels) + (Int64(CurY) * Int64(RowBytes)), ChunkH * RowBytes);
    W.Pad4();

    if not AConn.SendVoid(X11_OP_PUT_IMAGE, X11_IMAGE_FORMAT_ZPIXMAP, @W.Buf[0], W.Len) then
      Exit(False);

    Inc(CurY, ChunkH);
  end;

  Result := True;
end;

function X11GetImageZPixmap(AConn: TX11Connection; ADrawable: UInt32;
  AX, AY: Int16; AWidth, AHeight: UInt16; APlaneMask: UInt32; out APixels: TBytes): Boolean;
var
  W: TX11PacketWriter;
  Cookie: TX11Cookie;
  Reply: TBytes;
  Err: TX11RawError;
  DataLen: Int32;
begin
  Result := False;
  SetLength(APixels, 0);
  if (AConn = nil) or (AWidth = 0) or (AHeight = 0) then Exit;

  W.Reset(20);
  W.WriteU32(ADrawable);
  W.WriteI16(AX);
  W.WriteI16(AY);
  W.WriteU16(AWidth);
  W.WriteU16(AHeight);
  W.WriteU32(APlaneMask);
  if not AConn.SendRequest(X11_OP_GET_IMAGE, X11_IMAGE_FORMAT_ZPIXMAP, @W.Buf[0], W.Len, xrkReply, Cookie) then
    Exit;
  if not AConn.AwaitReply(Cookie, Reply, Err) then
    Exit;
  DataLen := Length(Reply) - 32;
  if DataLen <= 0 then Exit;
  SetLength(APixels, DataLen);
  Move(Reply[32], APixels[0], DataLen);
  Result := True;
end;

function X11QueryShmExtension(AConn: TX11Connection): TX11ShmInfo;
var
  Ext: TX11ExtensionInfo;
  Cookie: TX11Cookie;
  Reply: TBytes;
  Err: TX11RawError;
begin
  FillByte(Result, SizeOf(Result), 0);
  if AConn = nil then Exit;

  Ext := AConn.QueryExtensionSync('MIT-SHM');
  if not Ext.Present then Exit;

  if AConn.SendRequest(Ext.MajorOpcode, SHM_OP_QUERY_VERSION, nil, 0, xrkReply, Cookie) and
     AConn.AwaitReply(Cookie, Reply, Err) and (Length(Reply) >= 16) then
  begin
    Result.MajorOpcode  := Ext.MajorOpcode;
    Result.FirstEvent   := Ext.FirstEvent;
    Result.HasSharedPix := Reply[1] <> 0;
    Result.MajorVer     := ReadU16LE(Reply, 8);
    Result.MinorVer     := ReadU16LE(Reply, 10);
    Result.Available    := (Result.MajorVer > 1) or ((Result.MajorVer = 1) and (Result.MinorVer >= 2));
  end;
end;

function X11CreateShmSurface(AConn: TX11Connection; const AShm: TX11ShmInfo;
  AWidth, AHeight: Int32; out ASurface: TX11ShmSurface): Boolean;
var
  W: TX11PacketWriter;
  Cookie: TX11Cookie;
begin
  FillByte(ASurface, SizeOf(ASurface), 0);
  ASurface.Fd := -1;
  if (AConn = nil) or (not AShm.Available) or (AWidth <= 0) or (AHeight <= 0) then Exit(False);

  ASurface.Width := AWidth;
  ASurface.Height := AHeight;
  ASurface.ByteSize := Int64(AWidth) * Int64(AHeight) * 4;

  if not X11CreateShmFd(ASurface.ByteSize, ASurface.Fd, ASurface.Pixels) then
    Exit(False);

  ASurface.ShmSeg := AConn.GenerateId();
  W.Reset(16);
  W.WriteU32(ASurface.ShmSeg);
  W.WriteU8(1); // read_only = True
  W.WriteU8(0);
  W.WriteU16(0);

  if not AConn.SendRequestWithFd(AShm.MajorOpcode, SHM_OP_ATTACH_FD, @W.Buf[0], W.Len, ASurface.Fd, Cookie) then
  begin
    X11DestroyShmFd(ASurface.Fd, ASurface.Pixels, ASurface.ByteSize);
    ASurface.Fd := -1;
    ASurface.Pixels := nil;
    Exit(False);
  end;

  ASurface.Active := True;
  Result := True;
end;

procedure X11DestroyShmSurface(AConn: TX11Connection; const AShm: TX11ShmInfo;
  var ASurface: TX11ShmSurface);
var
  W: TX11PacketWriter;
begin
  if ASurface.Active and (AConn <> nil) and AConn.Connected and AShm.Available then
  begin
    W.Reset(8);
    W.WriteU32(ASurface.ShmSeg);
    AConn.SendVoid(AShm.MajorOpcode, SHM_OP_DETACH, @W.Buf[0], W.Len);
    AConn.Flush();
  end;
  X11DestroyShmFd(ASurface.Fd, ASurface.Pixels, ASurface.ByteSize);
  FillByte(ASurface, SizeOf(ASurface), 0);
  ASurface.Fd := -1;
end;

function X11ShmPutImage(AConn: TX11Connection; const AShm: TX11ShmInfo;
  ADrawable, AGC: UInt32; ADepth: Byte; const ASurface: TX11ShmSurface;
  ASrcX, ASrcY, AWidth, AHeight: UInt16; ADstX, ADstY: Int16; ASendEvent: Boolean): Boolean;
var
  W: TX11PacketWriter;
begin
  Result := False;
  if (AConn = nil) or (not AShm.Available) or (not ASurface.Active) then Exit;

  W.Reset(40);
  W.WriteU32(ADrawable);
  W.WriteU32(AGC);
  W.WriteU16(UInt16(ASurface.Width));
  W.WriteU16(UInt16(ASurface.Height));
  W.WriteU16(ASrcX);
  W.WriteU16(ASrcY);
  W.WriteU16(AWidth);
  W.WriteU16(AHeight);
  W.WriteI16(ADstX);
  W.WriteI16(ADstY);
  W.WriteU8(ADepth);
  W.WriteU8(X11_IMAGE_FORMAT_ZPIXMAP);
  if ASendEvent then W.WriteU8(1) else W.WriteU8(0);
  W.WriteU8(0);
  W.WriteU32(ASurface.ShmSeg);
  W.WriteU32(0);

  Result := AConn.SendVoid(AShm.MajorOpcode, SHM_OP_PUT_IMAGE, @W.Buf[0], W.Len);
end;

function X11DecodeEvent(const AShm: TX11ShmInfo; const ARaw: TBytes): TX11Event;
var
  Code: Byte;
  I: Int32;
begin
  FillByte(Result, SizeOf(Result), 0);
  if Length(ARaw) < 32 then Exit;

  Result.SendEvent := (ARaw[0] and $80) <> 0;
  Code := ARaw[0] and $7F;
  Result.RawType := Code;
  Result.Sequence := ReadU16LE(ARaw, 2);

  if AShm.Available and (Code = AShm.FirstEvent) then
  begin
    Result.Kind := xekShmCompletion;
    Result.Window := ReadU32LE(ARaw, 4);
    Exit;
  end;

  case Code of
    X11_EV_KEY_PRESS, X11_EV_KEY_RELEASE,
    X11_EV_BUTTON_PRESS, X11_EV_BUTTON_RELEASE,
    X11_EV_MOTION_NOTIFY:
      begin
        case Code of
          X11_EV_KEY_PRESS: Result.Kind := xekKeyPress;
          X11_EV_KEY_RELEASE: Result.Kind := xekKeyRelease;
          X11_EV_BUTTON_PRESS: Result.Kind := xekButtonPress;
          X11_EV_BUTTON_RELEASE: Result.Kind := xekButtonRelease;
          X11_EV_MOTION_NOTIFY: Result.Kind := xekMotionNotify;
        end;
        Result.Detail := ARaw[1];
        Result.Time   := ReadU32LE(ARaw, 4);
        Result.Root   := ReadU32LE(ARaw, 8);
        Result.Window := ReadU32LE(ARaw, 12);
        Result.Child  := ReadU32LE(ARaw, 16);
        Result.RootX  := ReadI16LE(ARaw, 20);
        Result.RootY  := ReadI16LE(ARaw, 22);
        Result.X      := ReadI16LE(ARaw, 24);
        Result.Y      := ReadI16LE(ARaw, 26);
        Result.State  := ReadU16LE(ARaw, 28);
      end;
    X11_EV_ENTER_NOTIFY, X11_EV_LEAVE_NOTIFY:
      begin
        if Code = X11_EV_ENTER_NOTIFY then Result.Kind := xekEnterNotify else Result.Kind := xekLeaveNotify;
        Result.Detail := ARaw[1];
        Result.Time   := ReadU32LE(ARaw, 4);
        Result.Root   := ReadU32LE(ARaw, 8);
        Result.Window := ReadU32LE(ARaw, 12);
        Result.Child  := ReadU32LE(ARaw, 16);
        Result.RootX  := ReadI16LE(ARaw, 20);
        Result.RootY  := ReadI16LE(ARaw, 22);
        Result.X      := ReadI16LE(ARaw, 24);
        Result.Y      := ReadI16LE(ARaw, 26);
        Result.State  := ReadU16LE(ARaw, 28);
        Result.Mode   := ARaw[30];
      end;
    X11_EV_FOCUS_IN, X11_EV_FOCUS_OUT:
      begin
        if Code = X11_EV_FOCUS_IN then Result.Kind := xekFocusIn else Result.Kind := xekFocusOut;
        Result.Detail := ARaw[1];
        Result.Window := ReadU32LE(ARaw, 4);
        Result.Mode   := ARaw[8];
      end;
    X11_EV_EXPOSE:
      begin
        Result.Kind   := xekExpose;
        Result.Window := ReadU32LE(ARaw, 4);
        Result.X      := Int32(ReadU16LE(ARaw, 8));
        Result.Y      := Int32(ReadU16LE(ARaw, 10));
        Result.Width  := Int32(ReadU16LE(ARaw, 12));
        Result.Height := Int32(ReadU16LE(ARaw, 14));
        Result.Count  := ReadU16LE(ARaw, 16);
      end;
    X11_EV_DESTROY_NOTIFY:
      begin
        Result.Kind   := xekDestroyNotify;
        Result.Parent := ReadU32LE(ARaw, 4);
        Result.Window := ReadU32LE(ARaw, 8);
      end;
    X11_EV_UNMAP_NOTIFY:
      begin
        Result.Kind   := xekUnmapNotify;
        Result.Parent := ReadU32LE(ARaw, 4);
        Result.Window := ReadU32LE(ARaw, 8);
      end;
    X11_EV_MAP_NOTIFY:
      begin
        Result.Kind          := xekMapNotify;
        Result.Parent        := ReadU32LE(ARaw, 4);
        Result.Window        := ReadU32LE(ARaw, 8);
        Result.OverrideRedir := ARaw[12] <> 0;
      end;
    X11_EV_MAP_REQUEST:
      begin
        Result.Kind   := xekMapRequest;
        Result.Parent := ReadU32LE(ARaw, 4);
        Result.Window := ReadU32LE(ARaw, 8);
      end;
    X11_EV_REPARENT_NOTIFY:
      begin
        Result.Kind          := xekReparentNotify;
        Result.Window        := ReadU32LE(ARaw, 8);
        Result.Parent        := ReadU32LE(ARaw, 12);
        Result.X             := ReadI16LE(ARaw, 16);
        Result.Y             := ReadI16LE(ARaw, 18);
        Result.OverrideRedir := ARaw[20] <> 0;
      end;
    X11_EV_CONFIGURE_NOTIFY:
      begin
        Result.Kind          := xekConfigureNotify;
        Result.Window        := ReadU32LE(ARaw, 8);
        Result.X             := Int32(ReadI16LE(ARaw, 16));
        Result.Y             := Int32(ReadI16LE(ARaw, 18));
        Result.Width         := Int32(ReadU16LE(ARaw, 20));
        Result.Height        := Int32(ReadU16LE(ARaw, 22));
        Result.BorderWidth   := Int32(ReadU16LE(ARaw, 24));
        Result.OverrideRedir := ARaw[26] <> 0;
      end;
    X11_EV_CONFIGURE_REQUEST:
      begin
        Result.Kind        := xekConfigureRequest;
        Result.Detail      := ARaw[1]; // stack_mode
        Result.Parent      := ReadU32LE(ARaw, 4);
        Result.Window      := ReadU32LE(ARaw, 8);
        Result.Child       := ReadU32LE(ARaw, 12); // sibling
        Result.X           := Int32(ReadI16LE(ARaw, 16));
        Result.Y           := Int32(ReadI16LE(ARaw, 18));
        Result.Width       := Int32(ReadU16LE(ARaw, 20));
        Result.Height      := Int32(ReadU16LE(ARaw, 22));
        Result.BorderWidth := Int32(ReadU16LE(ARaw, 24));
        Result.ValueMask   := ReadU16LE(ARaw, 26);
      end;
    X11_EV_PROPERTY_NOTIFY:
      begin
        Result.Kind   := xekPropertyNotify;
        Result.Window := ReadU32LE(ARaw, 4);
        Result.Atom   := ReadU32LE(ARaw, 8);
        Result.Time   := ReadU32LE(ARaw, 12);
        Result.Detail := ARaw[16]; // state: 0=NewValue, 1=Delete
      end;
    X11_EV_SELECTION_CLEAR:
      begin
        Result.Kind      := xekSelectionClear;
        Result.Time      := ReadU32LE(ARaw, 4);
        Result.Window    := ReadU32LE(ARaw, 8);
        Result.Selection := ReadU32LE(ARaw, 12);
      end;
    X11_EV_SELECTION_REQUEST:
      begin
        Result.Kind         := xekSelectionRequest;
        Result.Time         := ReadU32LE(ARaw, 4);
        Result.Window       := ReadU32LE(ARaw, 8); // owner
        Result.Requestor    := ReadU32LE(ARaw, 12);
        Result.Selection    := ReadU32LE(ARaw, 16);
        Result.Target       := ReadU32LE(ARaw, 20);
        Result.PropertyAtom := ReadU32LE(ARaw, 24);
      end;
    X11_EV_SELECTION_NOTIFY:
      begin
        Result.Kind         := xekSelectionNotify;
        Result.Time         := ReadU32LE(ARaw, 4);
        Result.Requestor    := ReadU32LE(ARaw, 8);
        Result.Window       := Result.Requestor;
        Result.Selection    := ReadU32LE(ARaw, 12);
        Result.Target       := ReadU32LE(ARaw, 16);
        Result.PropertyAtom := ReadU32LE(ARaw, 20);
      end;
    X11_EV_CLIENT_MESSAGE:
      begin
        Result.Kind        := xekClientMessage;
        Result.Detail      := ARaw[1];
        Result.Window      := ReadU32LE(ARaw, 4);
        Result.MessageType := ReadU32LE(ARaw, 8);
        for I := 0 to 4 do
          Result.Data32[I] := ReadU32LE(ARaw, 12 + I * 4);
      end;
    X11_EV_MAPPING_NOTIFY:
      begin
        Result.Kind   := xekMappingNotify;
        Result.Mode   := ARaw[4]; // request
        Result.Detail := ARaw[5]; // first_keycode
        Result.Count  := UInt16(ARaw[6]);
      end;
  end;
end;

function X11PollEvent(AConn: TX11Connection; const AShm: TX11ShmInfo; out AEvent: TX11Event): Boolean;
var
  Raw: TBytes;
begin
  Result := False;
  if (AConn <> nil) and AConn.PollRawEvent(Raw) then
  begin
    AEvent := X11DecodeEvent(AShm, Raw);
    Result := True;
  end;
end;

function X11WaitEvent(AConn: TX11Connection; const AShm: TX11ShmInfo; out AEvent: TX11Event;
  ATimeoutMs: Int32): Boolean;
var
  Raw: TBytes;
begin
  Result := False;
  if (AConn <> nil) and AConn.WaitRawEvent(Raw, ATimeoutMs) then
  begin
    AEvent := X11DecodeEvent(AShm, Raw);
    Result := True;
  end;
end;

end.
