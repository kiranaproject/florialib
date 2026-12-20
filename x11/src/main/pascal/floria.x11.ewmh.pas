unit Floria.X11.EWMH;

// Floria.X11.EWMH
// ===============
// Pure Pascal Extended Window Manager Hints (NetWM) protocol module replacing
// libxcb-ewmh. Batches all standard _NET_* atoms in a single round-trip.

interface

uses
  SysUtils, Floria.X11.Wire, Floria.X11.Core, Floria.X11.Selection;

const
  X11_EWMH_STATE_REMOVE = 0;
  X11_EWMH_STATE_ADD    = 1;
  X11_EWMH_STATE_TOGGLE = 2;

  X11_EWMH_CLIENT_SOURCE_NONE   = 0;
  X11_EWMH_CLIENT_SOURCE_NORMAL = 1;
  X11_EWMH_CLIENT_SOURCE_OTHER  = 2;

type
  TX11EwmhStrutPartial = record
    Left, Right, Top, Bottom: UInt32;
    LeftStartY, LeftEndY: UInt32;
    RightStartY, RightEndY: UInt32;
    TopStartX, TopEndX: UInt32;
    BottomStartX, BottomEndX: UInt32;
  end;

  TX11EwmhWorkAreaRect = record
    X, Y, Width, Height: UInt32;
  end;
  TX11EwmhWorkAreaArray = array of TX11EwmhWorkAreaRect;

  TX11EwmhConnection = class
  private
    FConn: TX11Connection;
    procedure InitAtoms();
  public
    UTF8_STRING               : UInt32;
    WM_STATE                  : UInt32;
    WM_PROTOCOLS              : UInt32;
    WM_DELETE_WINDOW          : UInt32;
    WM_TAKE_FOCUS             : UInt32;
    WM_CHANGE_STATE           : UInt32;
    _MOTIF_WM_HINTS           : UInt32;

    _NET_SUPPORTED            : UInt32;
    _NET_CLIENT_LIST          : UInt32;
    _NET_CLIENT_LIST_STACKING : UInt32;
    _NET_NUMBER_OF_DESKTOPS   : UInt32;
    _NET_DESKTOP_GEOMETRY     : UInt32;
    _NET_DESKTOP_VIEWPORT     : UInt32;
    _NET_CURRENT_DESKTOP      : UInt32;
    _NET_DESKTOP_NAMES        : UInt32;
    _NET_ACTIVE_WINDOW        : UInt32;
    _NET_WORKAREA             : UInt32;
    _NET_SUPPORTING_WM_CHECK  : UInt32;
    _NET_SHOWING_DESKTOP      : UInt32;

    _NET_CLOSE_WINDOW         : UInt32;
    _NET_MOVERESIZE_WINDOW    : UInt32;
    _NET_WM_MOVERESIZE        : UInt32;
    _NET_RESTACK_WINDOW       : UInt32;
    _NET_REQUEST_FRAME_EXTENTS: UInt32;

    _NET_WM_NAME              : UInt32;
    _NET_WM_VISIBLE_NAME      : UInt32;
    _NET_WM_ICON_NAME         : UInt32;
    _NET_WM_DESKTOP           : UInt32;
    _NET_WM_WINDOW_TYPE       : UInt32;
    _NET_WM_WINDOW_TYPE_DESKTOP: UInt32;
    _NET_WM_WINDOW_TYPE_DOCK  : UInt32;
    _NET_WM_WINDOW_TYPE_TOOLBAR: UInt32;
    _NET_WM_WINDOW_TYPE_MENU  : UInt32;
    _NET_WM_WINDOW_TYPE_UTILITY: UInt32;
    _NET_WM_WINDOW_TYPE_SPLASH: UInt32;
    _NET_WM_WINDOW_TYPE_DIALOG: UInt32;
    _NET_WM_WINDOW_TYPE_DROPDOWN_MENU: UInt32;
    _NET_WM_WINDOW_TYPE_POPUP_MENU: UInt32;
    _NET_WM_WINDOW_TYPE_TOOLTIP: UInt32;
    _NET_WM_WINDOW_TYPE_NOTIFICATION: UInt32;
    _NET_WM_WINDOW_TYPE_COMBO : UInt32;
    _NET_WM_WINDOW_TYPE_DND   : UInt32;
    _NET_WM_WINDOW_TYPE_NORMAL: UInt32;

    _NET_WM_STATE             : UInt32;
    _NET_WM_STATE_MODAL       : UInt32;
    _NET_WM_STATE_STICKY      : UInt32;
    _NET_WM_STATE_MAXIMIZED_VERT: UInt32;
    _NET_WM_STATE_MAXIMIZED_HORZ: UInt32;
    _NET_WM_STATE_SHADED      : UInt32;
    _NET_WM_STATE_SKIP_TASKBAR: UInt32;
    _NET_WM_STATE_SKIP_PAGER  : UInt32;
    _NET_WM_STATE_HIDDEN      : UInt32;
    _NET_WM_STATE_FULLSCREEN  : UInt32;
    _NET_WM_STATE_ABOVE       : UInt32;
    _NET_WM_STATE_BELOW       : UInt32;
    _NET_WM_STATE_DEMANDS_ATTENTION: UInt32;
    _NET_WM_STATE_FOCUSED     : UInt32;

    _NET_WM_ALLOWED_ACTIONS   : UInt32;
    _NET_WM_ACTION_MOVE       : UInt32;
    _NET_WM_ACTION_RESIZE     : UInt32;
    _NET_WM_ACTION_MINIMIZE   : UInt32;
    _NET_WM_ACTION_SHADE      : UInt32;
    _NET_WM_ACTION_STICK      : UInt32;
    _NET_WM_ACTION_MAXIMIZE_HORZ: UInt32;
    _NET_WM_ACTION_MAXIMIZE_VERT: UInt32;
    _NET_WM_ACTION_FULLSCREEN : UInt32;
    _NET_WM_ACTION_CHANGE_DESKTOP: UInt32;
    _NET_WM_ACTION_CLOSE      : UInt32;
    _NET_WM_ACTION_ABOVE      : UInt32;
    _NET_WM_ACTION_BELOW      : UInt32;

    _NET_WM_STRUT             : UInt32;
    _NET_WM_STRUT_PARTIAL     : UInt32;
    _NET_WM_PID               : UInt32;
    _NET_WM_USER_TIME         : UInt32;
    _NET_WM_ICON              : UInt32;
    _NET_FRAME_EXTENTS        : UInt32;
    _NET_WM_PING              : UInt32;
    _NET_WM_WINDOW_OPACITY    : UInt32;
    _NET_WM_ICON_GEOMETRY     : UInt32;

    constructor Create(AConn: TX11Connection);

    procedure SetSupported(ARoot: UInt32; const AAtoms: array of UInt32);
    procedure SetClientList(ARoot: UInt32; const AWindows: array of UInt32);
    procedure SetClientListStacking(ARoot: UInt32; const AWindows: array of UInt32);
    procedure SetActiveWindow(ARoot, AWindow: UInt32);
    procedure SetNumberOfDesktops(ARoot, ACount: UInt32);
    procedure SetCurrentDesktop(ARoot, ADesktop: UInt32);
    procedure SetDesktopNames(ARoot: UInt32; const ANames: array of string);
    procedure SetDesktopGeometry(ARoot, AWidth, AHeight: UInt32);
    procedure SetDesktopViewport(ARoot, AX, AY: UInt32);
    procedure SetWorkArea(ARoot: UInt32; const AAreas: array of TX11EwmhWorkAreaRect);
    procedure SetSupportingWmCheck(AWindow, ACheckWindow: UInt32);
    procedure SetShowingDesktop(ARoot: UInt32; AShowing: Boolean);

    procedure SetWmName(AWindow: UInt32; const ATitle: string);
    function GetWmNameSync(AWindow: UInt32): string;
    procedure SetWmDesktop(AWindow, ADesktop: UInt32);
    function GetWmDesktopSync(AWindow: UInt32; out ADesktop: UInt32): Boolean;
    procedure SetWmWindowType(AWindow: UInt32; const ATypes: array of UInt32);
    function GetWmWindowTypeSync(AWindow: UInt32): TX11UInt32Array;
    procedure SetWmState(AWindow: UInt32; const AStates: array of UInt32);
    function GetWmStateSync(AWindow: UInt32): TX11UInt32Array;
    procedure SetWmAllowedActions(AWindow: UInt32; const AActions: array of UInt32);
    procedure SetFrameExtents(AWindow, ALeft, ARight, ATop, ABottom: UInt32);
    procedure SetWmPid(AWindow, APid: UInt32);
    function GetWmPidSync(AWindow: UInt32; out APid: UInt32): Boolean;
    function GetWmIconGeometrySync(AWindow: UInt32; out AX, AY, AWidth, AHeight: Int32): Boolean;
    procedure SetWmUserTime(AWindow, ATime: UInt32);
    procedure SetWmWindowOpacity(AWindow: UInt32; AOpacity: Float32);
    function GetWmStrutPartialSync(AWindow: UInt32; out AStrut: TX11EwmhStrutPartial): Boolean;
    function GetWmStrutSync(AWindow: UInt32; out ALeft, ARight, ATop, ABottom: UInt32): Boolean;

    procedure RequestChangeWmState(ARoot, AWindow, AAction, AFirstProp, ASecondProp: UInt32;
      ASource: UInt32 = X11_EWMH_CLIENT_SOURCE_NORMAL);
    procedure RequestCloseWindow(ARoot, AWindow, ATime: UInt32; ASource: UInt32 = X11_EWMH_CLIENT_SOURCE_NORMAL);
    procedure RequestActiveWindow(ARoot, AWindow, ATime, ACurActive: UInt32;
      ASource: UInt32 = X11_EWMH_CLIENT_SOURCE_NORMAL);
    procedure RequestCurrentDesktop(ARoot, ADesktop, ATime: UInt32);
    procedure RequestWmMoveResize(ARoot, AWindow, AXRoot, AYRoot, ADirection, AButton: UInt32;
      ASource: UInt32 = X11_EWMH_CLIENT_SOURCE_NORMAL);

    property Conn: TX11Connection read FConn;
  end;

implementation

constructor TX11EwmhConnection.Create(AConn: TX11Connection);
begin
  inherited Create();
  FConn := AConn;
  InitAtoms();
end;

procedure TX11EwmhConnection.InitAtoms();
var
  Res: TX11UInt32Array;
begin
  if (FConn = nil) or (not FConn.Connected) then Exit;

  Res := X11InternAtomsBatch(FConn, [
    'UTF8_STRING',
    'WM_STATE',
    'WM_PROTOCOLS',
    'WM_DELETE_WINDOW',
    'WM_TAKE_FOCUS',
    'WM_CHANGE_STATE',
    '_MOTIF_WM_HINTS',
    '_NET_SUPPORTED',
    '_NET_CLIENT_LIST',
    '_NET_CLIENT_LIST_STACKING',
    '_NET_NUMBER_OF_DESKTOPS',
    '_NET_DESKTOP_GEOMETRY',
    '_NET_DESKTOP_VIEWPORT',
    '_NET_CURRENT_DESKTOP',
    '_NET_DESKTOP_NAMES',
    '_NET_ACTIVE_WINDOW',
    '_NET_WORKAREA',
    '_NET_SUPPORTING_WM_CHECK',
    '_NET_SHOWING_DESKTOP',
    '_NET_CLOSE_WINDOW',
    '_NET_MOVERESIZE_WINDOW',
    '_NET_WM_MOVERESIZE',
    '_NET_RESTACK_WINDOW',
    '_NET_REQUEST_FRAME_EXTENTS',
    '_NET_WM_NAME',
    '_NET_WM_VISIBLE_NAME',
    '_NET_WM_ICON_NAME',
    '_NET_WM_DESKTOP',
    '_NET_WM_WINDOW_TYPE',
    '_NET_WM_WINDOW_TYPE_DESKTOP',
    '_NET_WM_WINDOW_TYPE_DOCK',
    '_NET_WM_WINDOW_TYPE_TOOLBAR',
    '_NET_WM_WINDOW_TYPE_MENU',
    '_NET_WM_WINDOW_TYPE_UTILITY',
    '_NET_WM_WINDOW_TYPE_SPLASH',
    '_NET_WM_WINDOW_TYPE_DIALOG',
    '_NET_WM_WINDOW_TYPE_DROPDOWN_MENU',
    '_NET_WM_WINDOW_TYPE_POPUP_MENU',
    '_NET_WM_WINDOW_TYPE_TOOLTIP',
    '_NET_WM_WINDOW_TYPE_NOTIFICATION',
    '_NET_WM_WINDOW_TYPE_COMBO',
    '_NET_WM_WINDOW_TYPE_DND',
    '_NET_WM_WINDOW_TYPE_NORMAL',
    '_NET_WM_STATE',
    '_NET_WM_STATE_MODAL',
    '_NET_WM_STATE_STICKY',
    '_NET_WM_STATE_MAXIMIZED_VERT',
    '_NET_WM_STATE_MAXIMIZED_HORZ',
    '_NET_WM_STATE_SHADED',
    '_NET_WM_STATE_SKIP_TASKBAR',
    '_NET_WM_STATE_SKIP_PAGER',
    '_NET_WM_STATE_HIDDEN',
    '_NET_WM_STATE_FULLSCREEN',
    '_NET_WM_STATE_ABOVE',
    '_NET_WM_STATE_BELOW',
    '_NET_WM_STATE_DEMANDS_ATTENTION',
    '_NET_WM_STATE_FOCUSED',
    '_NET_WM_ALLOWED_ACTIONS',
    '_NET_WM_ACTION_MOVE',
    '_NET_WM_ACTION_RESIZE',
    '_NET_WM_ACTION_MINIMIZE',
    '_NET_WM_ACTION_SHADE',
    '_NET_WM_ACTION_STICK',
    '_NET_WM_ACTION_MAXIMIZE_HORZ',
    '_NET_WM_ACTION_MAXIMIZE_VERT',
    '_NET_WM_ACTION_FULLSCREEN',
    '_NET_WM_ACTION_CHANGE_DESKTOP',
    '_NET_WM_ACTION_CLOSE',
    '_NET_WM_ACTION_ABOVE',
    '_NET_WM_ACTION_BELOW',
    '_NET_WM_STRUT',
    '_NET_WM_STRUT_PARTIAL',
    '_NET_WM_PID',
    '_NET_WM_USER_TIME',
    '_NET_WM_ICON',
    '_NET_FRAME_EXTENTS',
    '_NET_WM_PING',
    '_NET_WM_WINDOW_OPACITY',
    '_NET_WM_ICON_GEOMETRY'
  ]);

  if Length(Res) < 79 then Exit;
  UTF8_STRING                     := Res[0];
  WM_STATE                        := Res[1];
  WM_PROTOCOLS                    := Res[2];
  WM_DELETE_WINDOW                := Res[3];
  WM_TAKE_FOCUS                   := Res[4];
  WM_CHANGE_STATE                 := Res[5];
  _MOTIF_WM_HINTS                 := Res[6];
  _NET_SUPPORTED                  := Res[7];
  _NET_CLIENT_LIST                := Res[8];
  _NET_CLIENT_LIST_STACKING       := Res[9];
  _NET_NUMBER_OF_DESKTOPS         := Res[10];
  _NET_DESKTOP_GEOMETRY           := Res[11];
  _NET_DESKTOP_VIEWPORT           := Res[12];
  _NET_CURRENT_DESKTOP            := Res[13];
  _NET_DESKTOP_NAMES              := Res[14];
  _NET_ACTIVE_WINDOW              := Res[15];
  _NET_WORKAREA                   := Res[16];
  _NET_SUPPORTING_WM_CHECK        := Res[17];
  _NET_SHOWING_DESKTOP            := Res[18];
  _NET_CLOSE_WINDOW               := Res[19];
  _NET_MOVERESIZE_WINDOW          := Res[20];
  _NET_WM_MOVERESIZE              := Res[21];
  _NET_RESTACK_WINDOW             := Res[22];
  _NET_REQUEST_FRAME_EXTENTS      := Res[23];
  _NET_WM_NAME                    := Res[24];
  _NET_WM_VISIBLE_NAME            := Res[25];
  _NET_WM_ICON_NAME               := Res[26];
  _NET_WM_DESKTOP                 := Res[27];
  _NET_WM_WINDOW_TYPE             := Res[28];
  _NET_WM_WINDOW_TYPE_DESKTOP     := Res[29];
  _NET_WM_WINDOW_TYPE_DOCK        := Res[30];
  _NET_WM_WINDOW_TYPE_TOOLBAR     := Res[31];
  _NET_WM_WINDOW_TYPE_MENU        := Res[32];
  _NET_WM_WINDOW_TYPE_UTILITY     := Res[33];
  _NET_WM_WINDOW_TYPE_SPLASH      := Res[34];
  _NET_WM_WINDOW_TYPE_DIALOG      := Res[35];
  _NET_WM_WINDOW_TYPE_DROPDOWN_MENU := Res[36];
  _NET_WM_WINDOW_TYPE_POPUP_MENU  := Res[37];
  _NET_WM_WINDOW_TYPE_TOOLTIP     := Res[38];
  _NET_WM_WINDOW_TYPE_NOTIFICATION:= Res[39];
  _NET_WM_WINDOW_TYPE_COMBO       := Res[40];
  _NET_WM_WINDOW_TYPE_DND         := Res[41];
  _NET_WM_WINDOW_TYPE_NORMAL      := Res[42];
  _NET_WM_STATE                   := Res[43];
  _NET_WM_STATE_MODAL             := Res[44];
  _NET_WM_STATE_STICKY            := Res[45];
  _NET_WM_STATE_MAXIMIZED_VERT    := Res[46];
  _NET_WM_STATE_MAXIMIZED_HORZ    := Res[47];
  _NET_WM_STATE_SHADED            := Res[48];
  _NET_WM_STATE_SKIP_TASKBAR      := Res[49];
  _NET_WM_STATE_SKIP_PAGER        := Res[50];
  _NET_WM_STATE_HIDDEN            := Res[51];
  _NET_WM_STATE_FULLSCREEN        := Res[52];
  _NET_WM_STATE_ABOVE             := Res[53];
  _NET_WM_STATE_BELOW             := Res[54];
  _NET_WM_STATE_DEMANDS_ATTENTION := Res[55];
  _NET_WM_STATE_FOCUSED           := Res[56];
  _NET_WM_ALLOWED_ACTIONS         := Res[57];
  _NET_WM_ACTION_MOVE             := Res[58];
  _NET_WM_ACTION_RESIZE           := Res[59];
  _NET_WM_ACTION_MINIMIZE         := Res[60];
  _NET_WM_ACTION_SHADE            := Res[61];
  _NET_WM_ACTION_STICK            := Res[62];
  _NET_WM_ACTION_MAXIMIZE_HORZ    := Res[63];
  _NET_WM_ACTION_MAXIMIZE_VERT    := Res[64];
  _NET_WM_ACTION_FULLSCREEN       := Res[65];
  _NET_WM_ACTION_CHANGE_DESKTOP   := Res[66];
  _NET_WM_ACTION_CLOSE            := Res[67];
  _NET_WM_ACTION_ABOVE            := Res[68];
  _NET_WM_ACTION_BELOW            := Res[69];
  _NET_WM_STRUT                   := Res[70];
  _NET_WM_STRUT_PARTIAL           := Res[71];
  _NET_WM_PID                     := Res[72];
  _NET_WM_USER_TIME               := Res[73];
  _NET_WM_ICON                    := Res[74];
  _NET_FRAME_EXTENTS              := Res[75];
  _NET_WM_PING                    := Res[76];
  _NET_WM_WINDOW_OPACITY          := Res[77];
  _NET_WM_ICON_GEOMETRY           := Res[78];
end;

procedure TX11EwmhConnection.SetSupported(ARoot: UInt32; const AAtoms: array of UInt32);
begin
  if Length(AAtoms) > 0 then
    X11ChangeProperty(FConn, ARoot, _NET_SUPPORTED, X11_ATOM_ATOM, 32, @AAtoms[0], UInt32(Length(AAtoms)))
  else
    X11ChangeProperty(FConn, ARoot, _NET_SUPPORTED, X11_ATOM_ATOM, 32, nil, 0);
end;

procedure TX11EwmhConnection.SetClientList(ARoot: UInt32; const AWindows: array of UInt32);
begin
  if Length(AWindows) > 0 then
    X11ChangeProperty(FConn, ARoot, _NET_CLIENT_LIST, X11_ATOM_WINDOW, 32, @AWindows[0], UInt32(Length(AWindows)))
  else
    X11ChangeProperty(FConn, ARoot, _NET_CLIENT_LIST, X11_ATOM_WINDOW, 32, nil, 0);
end;

procedure TX11EwmhConnection.SetClientListStacking(ARoot: UInt32; const AWindows: array of UInt32);
begin
  if Length(AWindows) > 0 then
    X11ChangeProperty(FConn, ARoot, _NET_CLIENT_LIST_STACKING, X11_ATOM_WINDOW, 32, @AWindows[0], UInt32(Length(AWindows)))
  else
    X11ChangeProperty(FConn, ARoot, _NET_CLIENT_LIST_STACKING, X11_ATOM_WINDOW, 32, nil, 0);
end;

procedure TX11EwmhConnection.SetActiveWindow(ARoot, AWindow: UInt32);
begin
  X11ChangeProperty(FConn, ARoot, _NET_ACTIVE_WINDOW, X11_ATOM_WINDOW, 32, @AWindow, 1);
end;

procedure TX11EwmhConnection.SetNumberOfDesktops(ARoot, ACount: UInt32);
begin
  X11ChangeProperty(FConn, ARoot, _NET_NUMBER_OF_DESKTOPS, X11_ATOM_CARDINAL, 32, @ACount, 1);
end;

procedure TX11EwmhConnection.SetCurrentDesktop(ARoot, ADesktop: UInt32);
begin
  X11ChangeProperty(FConn, ARoot, _NET_CURRENT_DESKTOP, X11_ATOM_CARDINAL, 32, @ADesktop, 1);
end;

procedure TX11EwmhConnection.SetDesktopNames(ARoot: UInt32; const ANames: array of string);
var
  Buf: TBytes;
  TotalLen, Off, I, J, L: Int32;
begin
  TotalLen := 0;
  for I := 0 to High(ANames) do
    Inc(TotalLen, Length(ANames[I]) + 1);
  if TotalLen = 0 then
  begin
    X11ChangeProperty(FConn, ARoot, _NET_DESKTOP_NAMES, UTF8_STRING, 8, nil, 0);
    Exit;
  end;
  SetLength(Buf, TotalLen);
  Off := 0;
  for I := 0 to High(ANames) do
  begin
    L := Length(ANames[I]);
    for J := 0 to L - 1 do
    begin
      Buf[Off] := Ord(ANames[I][J]);
      Inc(Off);
    end;
    Buf[Off] := 0;
    Inc(Off);
  end;
  X11ChangeProperty(FConn, ARoot, _NET_DESKTOP_NAMES, UTF8_STRING, 8, @Buf[0], UInt32(TotalLen));
end;

procedure TX11EwmhConnection.SetDesktopGeometry(ARoot, AWidth, AHeight: UInt32);
var
  Vals: array[0..1] of UInt32;
begin
  Vals[0] := AWidth;
  Vals[1] := AHeight;
  X11ChangeProperty(FConn, ARoot, _NET_DESKTOP_GEOMETRY, X11_ATOM_CARDINAL, 32, @Vals[0], 2);
end;

procedure TX11EwmhConnection.SetDesktopViewport(ARoot, AX, AY: UInt32);
var
  Vals: array[0..1] of UInt32;
begin
  Vals[0] := AX;
  Vals[1] := AY;
  X11ChangeProperty(FConn, ARoot, _NET_DESKTOP_VIEWPORT, X11_ATOM_CARDINAL, 32, @Vals[0], 2);
end;

procedure TX11EwmhConnection.SetWorkArea(ARoot: UInt32; const AAreas: array of TX11EwmhWorkAreaRect);
var
  Vals: array of UInt32;
  I: Int32;
begin
  if Length(AAreas) = 0 then
  begin
    X11ChangeProperty(FConn, ARoot, _NET_WORKAREA, X11_ATOM_CARDINAL, 32, nil, 0);
    Exit;
  end;
  SetLength(Vals, Length(AAreas) * 4);
  for I := 0 to High(AAreas) do
  begin
    Vals[I * 4 + 0] := AAreas[I].X;
    Vals[I * 4 + 1] := AAreas[I].Y;
    Vals[I * 4 + 2] := AAreas[I].Width;
    Vals[I * 4 + 3] := AAreas[I].Height;
  end;
  X11ChangeProperty(FConn, ARoot, _NET_WORKAREA, X11_ATOM_CARDINAL, 32, @Vals[0], UInt32(Length(Vals)));
end;

procedure TX11EwmhConnection.SetSupportingWmCheck(AWindow, ACheckWindow: UInt32);
begin
  X11ChangeProperty(FConn, AWindow, _NET_SUPPORTING_WM_CHECK, X11_ATOM_WINDOW, 32, @ACheckWindow, 1);
end;

procedure TX11EwmhConnection.SetShowingDesktop(ARoot: UInt32; AShowing: Boolean);
var
  V: UInt32;
begin
  if AShowing then V := 1 else V := 0;
  X11ChangeProperty(FConn, ARoot, _NET_SHOWING_DESKTOP, X11_ATOM_CARDINAL, 32, @V, 1);
end;

procedure TX11EwmhConnection.SetWmName(AWindow: UInt32; const ATitle: string);
begin
  X11SetWindowTitleUTF8(FConn, AWindow, _NET_WM_NAME, UTF8_STRING, ATitle);
end;

function TX11EwmhConnection.GetWmNameSync(AWindow: UInt32): string;
begin
  Result := X11GetPropertyString(FConn, AWindow, _NET_WM_NAME, UTF8_STRING);
end;

procedure TX11EwmhConnection.SetWmDesktop(AWindow, ADesktop: UInt32);
begin
  X11ChangeProperty(FConn, AWindow, _NET_WM_DESKTOP, X11_ATOM_CARDINAL, 32, @ADesktop, 1);
end;

function TX11EwmhConnection.GetWmDesktopSync(AWindow: UInt32; out ADesktop: UInt32): Boolean;
var
  Prop: TX11PropertyData;
begin
  Result := False;
  ADesktop := 0;
  if X11GetPropertySync(FConn, AWindow, _NET_WM_DESKTOP, X11_ATOM_CARDINAL, Prop, False) and
     (Prop.Format = 32) and (Length(Prop.Data) >= 4) then
  begin
    ADesktop := ReadU32LE(Prop.Data, 0);
    Result := True;
  end;
end;

procedure TX11EwmhConnection.SetWmWindowType(AWindow: UInt32; const ATypes: array of UInt32);
begin
  if Length(ATypes) > 0 then
    X11ChangeProperty(FConn, AWindow, _NET_WM_WINDOW_TYPE, X11_ATOM_ATOM, 32, @ATypes[0], UInt32(Length(ATypes)))
  else
    X11ChangeProperty(FConn, AWindow, _NET_WM_WINDOW_TYPE, X11_ATOM_ATOM, 32, nil, 0);
end;

function TX11EwmhConnection.GetWmWindowTypeSync(AWindow: UInt32): TX11UInt32Array;
var
  Prop: TX11PropertyData;
  I, Cnt: Int32;
begin
  SetLength(Result, 0);
  if X11GetPropertySync(FConn, AWindow, _NET_WM_WINDOW_TYPE, X11_ATOM_ATOM, Prop, False) and (Prop.Format = 32) then
  begin
    Cnt := Length(Prop.Data) div 4;
    SetLength(Result, Cnt);
    for I := 0 to Cnt - 1 do
      Result[I] := ReadU32LE(Prop.Data, I * 4);
  end;
end;

procedure TX11EwmhConnection.SetWmState(AWindow: UInt32; const AStates: array of UInt32);
begin
  if Length(AStates) > 0 then
    X11ChangeProperty(FConn, AWindow, _NET_WM_STATE, X11_ATOM_ATOM, 32, @AStates[0], UInt32(Length(AStates)))
  else
    X11ChangeProperty(FConn, AWindow, _NET_WM_STATE, X11_ATOM_ATOM, 32, nil, 0);
end;

function TX11EwmhConnection.GetWmStateSync(AWindow: UInt32): TX11UInt32Array;
var
  Prop: TX11PropertyData;
  I, Cnt: Int32;
begin
  SetLength(Result, 0);
  if X11GetPropertySync(FConn, AWindow, _NET_WM_STATE, X11_ATOM_ATOM, Prop, False) and (Prop.Format = 32) then
  begin
    Cnt := Length(Prop.Data) div 4;
    SetLength(Result, Cnt);
    for I := 0 to Cnt - 1 do
      Result[I] := ReadU32LE(Prop.Data, I * 4);
  end;
end;

procedure TX11EwmhConnection.SetWmAllowedActions(AWindow: UInt32; const AActions: array of UInt32);
begin
  if Length(AActions) > 0 then
    X11ChangeProperty(FConn, AWindow, _NET_WM_ALLOWED_ACTIONS, X11_ATOM_ATOM, 32, @AActions[0], UInt32(Length(AActions)))
  else
    X11ChangeProperty(FConn, AWindow, _NET_WM_ALLOWED_ACTIONS, X11_ATOM_ATOM, 32, nil, 0);
end;

procedure TX11EwmhConnection.SetFrameExtents(AWindow, ALeft, ARight, ATop, ABottom: UInt32);
var
  Vals: array[0..3] of UInt32;
begin
  Vals[0] := ALeft;
  Vals[1] := ARight;
  Vals[2] := ATop;
  Vals[3] := ABottom;
  X11ChangeProperty(FConn, AWindow, _NET_FRAME_EXTENTS, X11_ATOM_CARDINAL, 32, @Vals[0], 4);
end;

procedure TX11EwmhConnection.SetWmPid(AWindow, APid: UInt32);
begin
  X11ChangeProperty(FConn, AWindow, _NET_WM_PID, X11_ATOM_CARDINAL, 32, @APid, 1);
end;

function TX11EwmhConnection.GetWmPidSync(AWindow: UInt32; out APid: UInt32): Boolean;
var
  Prop: TX11PropertyData;
begin
  Result := False;
  APid := 0;
  if X11GetPropertySync(FConn, AWindow, _NET_WM_PID, X11_ATOM_CARDINAL, Prop, False) and
     (Prop.Format = 32) and (Length(Prop.Data) >= 4) then
  begin
    APid := ReadU32LE(Prop.Data, 0);
    Result := True;
  end;
end;

function TX11EwmhConnection.GetWmIconGeometrySync(AWindow: UInt32; out AX, AY, AWidth, AHeight: Int32): Boolean;
var
  Prop: TX11PropertyData;
begin
  Result := False;
  AX := 0; AY := 0; AWidth := 0; AHeight := 0;
  if X11GetPropertySync(FConn, AWindow, _NET_WM_ICON_GEOMETRY, X11_ATOM_CARDINAL, Prop, False) and
     (Prop.Format = 32) and (Prop.PropType = X11_ATOM_CARDINAL) and (Length(Prop.Data) >= 16) then
  begin
    AX := ReadI32LE(Prop.Data, 0);
    AY := ReadI32LE(Prop.Data, 4);
    AWidth := ReadI32LE(Prop.Data, 8);
    AHeight := ReadI32LE(Prop.Data, 12);
    Result := True;
  end;
end;

procedure TX11EwmhConnection.SetWmUserTime(AWindow, ATime: UInt32);
begin
  X11ChangeProperty(FConn, AWindow, _NET_WM_USER_TIME, X11_ATOM_CARDINAL, 32, @ATime, 1);
end;

procedure TX11EwmhConnection.SetWmWindowOpacity(AWindow: UInt32; AOpacity: Float32);
var
  Val: UInt32;
begin
  if AOpacity <= 0.0 then
    Val := 0
  else if AOpacity >= 1.0 then
    Val := $FFFFFFFF
  else
    Val := UInt32(Round(Float64(AOpacity) * 4294967295.0));
  X11ChangeProperty(FConn, AWindow, _NET_WM_WINDOW_OPACITY, X11_ATOM_CARDINAL, 32, @Val, 1);
end;

function TX11EwmhConnection.GetWmStrutPartialSync(AWindow: UInt32; out AStrut: TX11EwmhStrutPartial): Boolean;
var
  Prop: TX11PropertyData;
begin
  Result := False;
  FillByte(AStrut, SizeOf(AStrut), 0);
  if X11GetPropertySync(FConn, AWindow, _NET_WM_STRUT_PARTIAL, X11_ATOM_CARDINAL, Prop, False) and
     (Prop.Format = 32) and (Length(Prop.Data) >= 48) then
  begin
    AStrut.Left         := ReadU32LE(Prop.Data, 0);
    AStrut.Right        := ReadU32LE(Prop.Data, 4);
    AStrut.Top          := ReadU32LE(Prop.Data, 8);
    AStrut.Bottom       := ReadU32LE(Prop.Data, 12);
    AStrut.LeftStartY   := ReadU32LE(Prop.Data, 16);
    AStrut.LeftEndY     := ReadU32LE(Prop.Data, 20);
    AStrut.RightStartY  := ReadU32LE(Prop.Data, 24);
    AStrut.RightEndY    := ReadU32LE(Prop.Data, 28);
    AStrut.TopStartX    := ReadU32LE(Prop.Data, 32);
    AStrut.TopEndX      := ReadU32LE(Prop.Data, 36);
    AStrut.BottomStartX := ReadU32LE(Prop.Data, 40);
    AStrut.BottomEndX   := ReadU32LE(Prop.Data, 44);
    Result := True;
  end;
end;

function TX11EwmhConnection.GetWmStrutSync(AWindow: UInt32; out ALeft, ARight, ATop, ABottom: UInt32): Boolean;
var
  Prop: TX11PropertyData;
begin
  Result := False;
  ALeft := 0; ARight := 0; ATop := 0; ABottom := 0;
  if X11GetPropertySync(FConn, AWindow, _NET_WM_STRUT, X11_ATOM_CARDINAL, Prop, False) and
     (Prop.Format = 32) and (Length(Prop.Data) >= 16) then
  begin
    ALeft   := ReadU32LE(Prop.Data, 0);
    ARight  := ReadU32LE(Prop.Data, 4);
    ATop    := ReadU32LE(Prop.Data, 8);
    ABottom := ReadU32LE(Prop.Data, 12);
    Result := True;
  end;
end;

procedure TX11EwmhConnection.RequestChangeWmState(ARoot, AWindow, AAction, AFirstProp, ASecondProp, ASource: UInt32);
begin
  X11SendClientMessage32(FConn, ARoot, AWindow, _NET_WM_STATE,
    X11_EVENT_MASK_SUBSTRUCTURE_REDIRECT or X11_EVENT_MASK_SUBSTRUCTURE_NOTIFY,
    32, AAction, AFirstProp, ASecondProp, ASource, 0);
end;

procedure TX11EwmhConnection.RequestCloseWindow(ARoot, AWindow, ATime, ASource: UInt32);
begin
  X11SendClientMessage32(FConn, ARoot, AWindow, _NET_CLOSE_WINDOW,
    X11_EVENT_MASK_SUBSTRUCTURE_REDIRECT or X11_EVENT_MASK_SUBSTRUCTURE_NOTIFY,
    32, ATime, ASource, 0, 0, 0);
end;

procedure TX11EwmhConnection.RequestActiveWindow(ARoot, AWindow, ATime, ACurActive, ASource: UInt32);
begin
  X11SendClientMessage32(FConn, ARoot, AWindow, _NET_ACTIVE_WINDOW,
    X11_EVENT_MASK_SUBSTRUCTURE_REDIRECT or X11_EVENT_MASK_SUBSTRUCTURE_NOTIFY,
    32, ASource, ATime, ACurActive, 0, 0);
end;

procedure TX11EwmhConnection.RequestCurrentDesktop(ARoot, ADesktop, ATime: UInt32);
begin
  X11SendClientMessage32(FConn, ARoot, ARoot, _NET_CURRENT_DESKTOP,
    X11_EVENT_MASK_SUBSTRUCTURE_REDIRECT or X11_EVENT_MASK_SUBSTRUCTURE_NOTIFY,
    32, ADesktop, ATime, 0, 0, 0);
end;

procedure TX11EwmhConnection.RequestWmMoveResize(ARoot, AWindow, AXRoot, AYRoot, ADirection, AButton, ASource: UInt32);
begin
  X11SendClientMessage32(FConn, ARoot, AWindow, _NET_WM_MOVERESIZE,
    X11_EVENT_MASK_SUBSTRUCTURE_REDIRECT or X11_EVENT_MASK_SUBSTRUCTURE_NOTIFY,
    32, AXRoot, AYRoot, ADirection, AButton, ASource);
end;

end.
