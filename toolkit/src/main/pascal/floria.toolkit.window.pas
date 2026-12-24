unit Floria.Toolkit.Window;


interface

uses
  SysUtils, Classes, Floria.Geometry, Generics.Collections,
  Floria.Canvas.CPU, Floria.Toolkit.Types, Floria.Toolkit.Canvas,
  Floria.Toolkit.Widget, Floria.Toolkit.Theme, Floria.Toolkit.CSS;

type
  TFtWindowType = Floria.Toolkit.Types.TFtWindowType;
  TFtDropAction = Floria.Toolkit.Types.TFtDropAction;
  TFtWindowControlsInset = Floria.Toolkit.Types.TFtWindowControlsInset;
  TFtWindowControlsInsetChangedEvent = Floria.Toolkit.Types.TFtWindowControlsInsetChangedEvent;

const
  mrNone   = Floria.Toolkit.Types.mrNone;
  mrOk     = Floria.Toolkit.Types.mrOk;
  mrCancel = Floria.Toolkit.Types.mrCancel;
  mrYes    = Floria.Toolkit.Types.mrYes;
  mrNo     = Floria.Toolkit.Types.mrNo;
  mrAbort  = Floria.Toolkit.Types.mrAbort;
  mrRetry  = Floria.Toolkit.Types.mrRetry;
  mrIgnore = Floria.Toolkit.Types.mrIgnore;
  mrClose  = Floria.Toolkit.Types.mrClose;

  ftwtNormal       = Floria.Toolkit.Types.ftwtNormal;
  ftwtDialog       = Floria.Toolkit.Types.ftwtDialog;
  ftwtPopupMenu    = Floria.Toolkit.Types.ftwtPopupMenu;
  ftwtDropdownMenu = Floria.Toolkit.Types.ftwtDropdownMenu;
  ftwtTooltip      = Floria.Toolkit.Types.ftwtTooltip;
  ftwtUtility      = Floria.Toolkit.Types.ftwtUtility;
  ftwtDock         = Floria.Toolkit.Types.ftwtDock;
  ftwtDesktop      = Floria.Toolkit.Types.ftwtDesktop;

  ftdaNone    = Floria.Toolkit.Types.ftdaNone;
  ftdaCopy    = Floria.Toolkit.Types.ftdaCopy;
  ftdaMove    = Floria.Toolkit.Types.ftdaMove;
  ftdaLink    = Floria.Toolkit.Types.ftdaLink;
  ftdaAsk     = Floria.Toolkit.Types.ftdaAsk;
  ftdaPrivate = Floria.Toolkit.Types.ftdaPrivate;

type
  TFtSelectionLostHandler = procedure();
  TFtWindowResizeEvent       = procedure(Sender: TObject; ANewWidth, ANewHeight: Int32) of object;
  TFtWindowMouseEvent        = procedure(Sender: TObject; AX, AY, AButton: Int32) of object;
  TFtWindowMouseMoveEvent    = procedure(Sender: TObject; AX, AY: Int32) of object;
  TFtWindowKeyEvent          = procedure(Sender: TObject; AKey: UInt32; AIsDown: Boolean) of object;
  TFtWindowCloseEvent        = function(Sender: TObject): Boolean of object;
  // Called when a popup holding a popup grab has to close: the user pressed outside it,
  // or pressed Escape. The grab is released before this runs, so a handler only has to
  // hide or free the window.
  TFtWindowPopupDismissEvent = procedure(Sender: TObject) of object;
  TFtWindowDropEnterEvent    = function(Sender: TObject; AX, AY: Int32; const AMimeTypes: string; AActions: Int32): TFtDropAction of object;
  TFtWindowDropOverEvent     = function(Sender: TObject; AX, AY: Int32; AState: UInt32; APreferredAction: TFtDropAction): TFtDropAction of object;
  TFtWindowDropLeaveEvent    = procedure(Sender: TObject) of object;
  TFtWindowDropDataEvent     = function(Sender: TObject; AX, AY: Int32; AAction: TFtDropAction; AState: UInt32; const AMimeType, AData: string): Boolean of object;

  TFtCustomWindow = class(TFtWidget)
  protected
    FTitle: string;
    FWindowClass: string;
    FBorderless: Boolean;
    FSkipTaskbar: Boolean;
    FWindowType: TFtWindowType;
    FWindowOpacity: Float64;
    FBackgroundOpacity: Float64;
    FBackgroundBlur: Boolean;
    FHoverWidget: TFtWidget;
    FPressedWidget: TFtWidget;
    FFocusedWidget: TFtWidget;
    FMainMenu: TFtWidget;
    FActivePopup: TFtWidget;
    FRootLayout: TFtWidget;
    FNeedsRepaint: Boolean;
    FDirtyLeft: Int32;
    FDirtyTop: Int32;
    FDirtyRight: Int32;
    FDirtyBottom: Int32;
    FHasDirtyRect: Boolean;
    FFullRepaint: Boolean;
    FPixelBuffer: PByte;
    FCanvas: TFtCanvas;
    FModalResult: Int32;
    FIsModal: Boolean;
    FOnResize: TFtWindowResizeEvent;
    FOnMouseDown: TFtWindowMouseEvent;
    FOnMouseUp: TFtWindowMouseEvent;
    FOnMouseMove: TFtWindowMouseMoveEvent;
    FOnKey: TFtWindowKeyEvent;
    FOnClose: TFtWindowCloseEvent;
    FOnDropEnter: TFtWindowDropEnterEvent;
    FOnDropOver: TFtWindowDropOverEvent;
    FOnDropLeave: TFtWindowDropLeaveEvent;
    FOnDropData: TFtWindowDropDataEvent;
    FExtendedClientArea: Boolean;
    FWindowControlsInset: TFtWindowControlsInset;
    FOnControlsInsetChanged: TFtWindowControlsInsetChangedEvent;
    FOnPopupDismiss: TFtWindowPopupDismissEvent;

    procedure OnThemeChanged(); virtual;
    procedure OnStyleSheetChanged(); virtual;
    procedure SetVisible(AValue: Boolean); override;
    procedure DoResize(ANewWidth, ANewHeight: Int32); virtual;
    procedure DoMouseDown(AX, AY, AButton: Int32); virtual;
    procedure DoMouseUp(AX, AY, AButton: Int32); virtual;
    procedure DoMouseMove(AX, AY: Int32); virtual;
    procedure DoKey(AKey: UInt32; AIsDown: Boolean); virtual;
  public
    function  DoClose(): Boolean; virtual;
    procedure DoPopupDismiss(); virtual;
    function  DoDropEnter(AX, AY: Int32; const AMimeTypes: string; AActions: Int32): TFtDropAction; virtual;
    function  DoDropOver(AX, AY: Int32; AState: UInt32; APreferredAction: TFtDropAction): TFtDropAction; virtual;
    procedure DoDropLeave(); virtual;
    function  DoDropData(AX, AY: Int32; AAction: TFtDropAction; AState: UInt32; const AMimeType, AData: string): Boolean; virtual;
    procedure DoControlsInsetChanged(const AInset: TFtWindowControlsInset); virtual;
    constructor Create(W, H: Int32; const ATitle: string = ''); reintroduce;
    destructor Destroy(); override;

    function GetElementType(): string; override;
    function GetScreenWidth(): Int32; virtual;
    function GetScreenHeight(): Int32; virtual;
    function GetWindowOpacity(): Float64; virtual;
    function GetBackgroundOpacity(): Float64; virtual;
    function GetBackgroundBlur(): Boolean; virtual;

    // Platform-dependent virtual hook methods
    procedure Show(); virtual;
    procedure Hide(); virtual;
    procedure Repaint(); virtual;
    procedure Resize(NewW, NewH: Int32; AApplyToBackend: Boolean = True); virtual;
    procedure SetPosition(NewX, NewY: Int32); virtual;
    procedure GetPosition(out OutX, OutY: Int32); virtual;
    function ClientToScreen(AX, AY: Int32): TPoint; virtual;
    function ScreenToClient(AX, AY: Int32): TPoint; virtual;
    procedure SetTitle(const ATitle: string); virtual;
    procedure SetWindowClass(const AValue: string); virtual;
    procedure SetBorderless(ABorderless: Boolean); virtual;
    procedure SetSkipTaskbar(ASkip: Boolean); virtual;
    procedure SetWindowType(AType: TFtWindowType); virtual;
    procedure SetStrutPartial(ALeft, ARight, ATop, ABottom: UInt32;
                              ALeftStartY, ALeftEndY, ARightStartY, ARightEndY,
                              ATopStartX, ATopEndX, ABottomStartX, ABottomEndX: UInt32); virtual;
    procedure SetIsModal(AValue: Boolean); virtual;
    procedure SetWindowOpacity(AOpacity: Float64); virtual;
    procedure SetOpacity(AValue: Float64); override;
    procedure SetBackgroundOpacity(AValue: Float64); virtual;
    procedure SetBackgroundBlur(AValue: Boolean); virtual;
    procedure SetExtendedClientArea(AValue: Boolean); virtual;
    procedure SetHardwareAccelerated(AValue: Boolean); virtual;
    procedure BeginWindowMove(const ARootX, ARootY: Int32); virtual;
    procedure BeginWindowResize(const ARootX, ARootY: Int32; const ADirection: Int32); virtual;
    procedure OnWindowControlsInsetChanged(); virtual;
    procedure BringToFront(); virtual;
    procedure UpdateCursor(); virtual;
    procedure ClaimClipboard(); virtual;
    procedure ClaimPrimarySelection(const AText: string); virtual;
    procedure ClearPrimarySelection(); virtual;
    function FetchClipboardText(): string; virtual;
    function FetchPrimarySelectionText(): string; virtual;
    procedure GrabInput(); virtual;
    // A grab that routes every pointer event to this window, including events that
    // would otherwise go to another window of the same client. An outside click then
    // arrives here with coordinates outside the window, which is what makes
    // OnPopupDismiss possible. Menus use GrabInput instead: they need clicks inside
    // their own application to keep flowing normally, so clicking another menu title
    // switches menus rather than closing them.
    procedure GrabPopupInput(); virtual;
    // Releases the popup grab and calls OnPopupDismiss. Public so a caller can close a
    // popup for its own reasons (the icon being clicked again, for instance) without
    // duplicating the ungrab-then-notify order.
    procedure DismissPopup(); virtual;
    procedure UngrabInput(); virtual;
    function GetNativeHandle(): Pointer; virtual;
    function BeginDragUris(const AUris: string; AAllowedActions: Int32 = $07): Int32; virtual;

    // Platform-independent widget, focus & dirty rect logic
    procedure Invalidate(); override;
    procedure InvalidateRect(AX, AY, AW, AH: Int32); override;
    procedure WidgetDestroyed(AWidget: TFtWidget); override;
    procedure RequestFocus(AWidget: TFtWidget); override;
    procedure SetFocusedWidget(AWidget: TFtWidget); virtual;
    procedure FocusNext(ABackward: Boolean = False); virtual;
    procedure SetActivePopup(APopup: TFtWidget); virtual;
    procedure ClearActivePopup(); virtual;
    procedure Close(); virtual;
    function ShowModal(): Int32; virtual;
    procedure SetRootLayout(ALayout: TFtWidget); virtual;
    procedure SetLayout(ALayout: TFtWidget); virtual;
    procedure SetSize(AW, AH: Int32); virtual;
    // Event overrides
    procedure MouseDown(AX, AY: Int32; AButton: Int32); override;
    procedure MouseUp(AX, AY: Int32; AButton: Int32); override;
    procedure MouseMove(AX, AY: Int32); override;
    procedure KeyDown(AKeySym: UInt32; AState: UInt32; const AChar: string); override;
    procedure KeyUp(AKeySym: UInt32; AState: UInt32); override;

    property Canvas: TFtCanvas read FCanvas;
    property PixelBuffer: PByte read FPixelBuffer;
    property Title: string read FTitle write SetTitle;
    property WindowClass: string read FWindowClass write SetWindowClass;
    property Borderless: Boolean read FBorderless write SetBorderless;
    property ExtendedClientArea: Boolean read FExtendedClientArea write SetExtendedClientArea;
    property WindowControlsInset: TFtWindowControlsInset read FWindowControlsInset write FWindowControlsInset;
    property OnControlsInsetChanged: TFtWindowControlsInsetChangedEvent read FOnControlsInsetChanged write FOnControlsInsetChanged;
    property NativeHandle: Pointer read GetNativeHandle;
    property SkipTaskbar: Boolean read FSkipTaskbar write SetSkipTaskbar;
    property WindowType: TFtWindowType read FWindowType write SetWindowType;
    property WindowOpacity: Float64 read GetWindowOpacity write SetWindowOpacity;
    property BackgroundOpacity: Float64 read GetBackgroundOpacity write SetBackgroundOpacity;
    property BackgroundBlur: Boolean read GetBackgroundBlur write SetBackgroundBlur;
    property RootLayout: TFtWidget read FRootLayout write SetRootLayout;
    property FocusedWidget: TFtWidget read FFocusedWidget;
    property HoverWidget: TFtWidget read FHoverWidget;
    property PressedWidget: TFtWidget read FPressedWidget;
    property MainMenu: TFtWidget read FMainMenu write FMainMenu;
    property ActivePopup: TFtWidget read FActivePopup write SetActivePopup;
    property ScreenWidth: Int32 read GetScreenWidth;
    property ScreenHeight: Int32 read GetScreenHeight;
    property NeedsRepaint: Boolean read FNeedsRepaint write FNeedsRepaint;
    property HasDirtyRect: Boolean read FHasDirtyRect write FHasDirtyRect;
    property FullRepaint: Boolean read FFullRepaint write FFullRepaint;
    property DirtyLeft: Int32 read FDirtyLeft write FDirtyLeft;
    property DirtyTop: Int32 read FDirtyTop write FDirtyTop;
    property DirtyRight: Int32 read FDirtyRight write FDirtyRight;
    property DirtyBottom: Int32 read FDirtyBottom write FDirtyBottom;
    property ModalResult: Int32 read FModalResult write FModalResult;
    property IsModal: Boolean read FIsModal write SetIsModal;
    property OnResize: TFtWindowResizeEvent read FOnResize write FOnResize;
    property OnMouseDown: TFtWindowMouseEvent read FOnMouseDown write FOnMouseDown;
    property OnMouseUp: TFtWindowMouseEvent read FOnMouseUp write FOnMouseUp;
    property OnMouseMove: TFtWindowMouseMoveEvent read FOnMouseMove write FOnMouseMove;
    property OnKey: TFtWindowKeyEvent read FOnKey write FOnKey;
    property OnWindowKey: TFtWindowKeyEvent read FOnKey write FOnKey;
    property OnPopupDismiss: TFtWindowPopupDismissEvent read FOnPopupDismiss write FOnPopupDismiss;
    property OnClose: TFtWindowCloseEvent read FOnClose write FOnClose;
    property OnDropEnter: TFtWindowDropEnterEvent read FOnDropEnter write FOnDropEnter;
    property OnDropOver: TFtWindowDropOverEvent read FOnDropOver write FOnDropOver;
    property OnDropLeave: TFtWindowDropLeaveEvent read FOnDropLeave write FOnDropLeave;
    property OnDropData: TFtWindowDropDataEvent read FOnDropData write FOnDropData;
  end;

  TFtWindowFactory = function(W, H: Int32; const ATitle: string): TFtCustomWindow;

var
  GWindows: TList<Pointer> = nil;
  GActiveWindow: TFtCustomWindow = nil;
  GDefaultWindowFactory: TFtWindowFactory = nil;
  GGrabbedPopup: TFtWidget = nil;
  // The window holding a popup grab, when it is not a menu. Menus are tracked by
  // GGrabbedPopup instead, because keyboard navigation needs the menu object itself.
  GModalWindow: TFtCustomWindow = nil;
  gClipboardText: string = '';
  gPrimarySelectionText: string = '';
  gOnPrimarySelectionLost: TFtSelectionLostHandler = nil;

function GGrabbedPopupWindow(): TFtCustomWindow;
procedure SetGGrabbedPopupWindow(AWindow: TFtCustomWindow);

function FtCreateWindow(W, H: Int32; const Title: string = ''; AType: TFtWindowType = ftwtNormal): TFtCustomWindow;
procedure FtRegisterWindowFactory(AFactory: TFtWindowFactory);
function FtGetActiveWindow(): TFtCustomWindow;
procedure FtSetActiveWindow(AWindow: TFtCustomWindow);

procedure FtSetClipboardText(const AText: string);
function FtGetClipboardText(): string;
procedure FtClaimPrimarySelection(const AText: string);
procedure FtClearPrimarySelection();
procedure FtSetSelectionLostHandler(AHandler: TFtSelectionLostHandler);

procedure FtGrabMenuInput(AWindow: TFtCustomWindow);
procedure FtUngrabMenuInput(AWindow: TFtCustomWindow);

function FindFocusableWidget(AWidget: TFtWidget): TFtWidget;

{ Backend hook: the X11 backend registers FtBackendProcessEvents here so
  TFtCustomWindow.ShowModal can call it without a circular unit dependency. }
type
  TFtProcessEventsProc = procedure();
  TFtIsWindowResizingFunc = function(): Boolean;

procedure FtRegisterProcessEventsProc(AProc: TFtProcessEventsProc);
function FtIsWindowResizing(): Boolean;

var
  GProcessEventsProc: TFtProcessEventsProc = nil;
  GIsWindowResizingFunc: TFtIsWindowResizingFunc = nil;

implementation

var
  GGrabbedPopupWindowRef: Pointer = nil;

function GGrabbedPopupWindow(): TFtCustomWindow;
begin
  Result := TFtCustomWindow(GGrabbedPopupWindowRef);
end;

procedure SetGGrabbedPopupWindow(AWindow: TFtCustomWindow);
begin
  GGrabbedPopupWindowRef := Pointer(AWindow);
end;

function FtIsWindowResizing(): Boolean;
begin
  if Assigned(GIsWindowResizingFunc) then
    Result := GIsWindowResizingFunc()
  else
    Result := False;
end;

type
  TFtWindowBroadcaster = class
    procedure HandleThemeChanged();
    procedure HandleStyleSheetChanged();
  end;

var
  GBroadcaster: TFtWindowBroadcaster = nil;

procedure TFtWindowBroadcaster.HandleThemeChanged();
var
  i: Int32;
begin
  if Assigned(GWindows) then
  begin
    for i := 0 to GWindows.Count - 1 do
      TFtCustomWindow(GWindows[i]).OnThemeChanged();
  end;
end;

procedure TFtWindowBroadcaster.HandleStyleSheetChanged();
var
  i: Int32;
begin
  if Assigned(FtGetTheme()) then
    FtGetTheme().InvalidateColorCache();
  if Assigned(GWindows) then
  begin
    for i := 0 to GWindows.Count - 1 do
      TFtCustomWindow(GWindows[i]).OnStyleSheetChanged();
  end;
end;

function FindFocusableWidget(AWidget: TFtWidget): TFtWidget;
var
  w: TFtWidget;
begin
  w := AWidget;
  while Assigned(w) do
  begin
    if w.CanFocus() then
      Exit(w);
    w := w.Parent;
  end;
  Result := nil;
end;

procedure FtRegisterProcessEventsProc(AProc: TFtProcessEventsProc);
begin
  GProcessEventsProc := AProc;
end;

{ TFtCustomWindow }

constructor TFtCustomWindow.Create(W, H: Int32; const ATitle: string);
begin
  inherited Create(nil);
  FTitle := ATitle;
  FWindowClass := '';
  X := 0;
  Y := 0;
  Width := W;
  Height := H;
  Visible := False;
  FBorderless := False;
  FSkipTaskbar := False;
  FWindowType := ftwtNormal;
  FWindowOpacity := 1.0;
  FBackgroundOpacity := 1.0;
  FBackgroundBlur := False;
  FHoverWidget := nil;
  FPressedWidget := nil;
  FFocusedWidget := nil;
  FMainMenu := nil;
  FActivePopup := nil;
  FNeedsRepaint := True;
  FFullRepaint := True;
  FHasDirtyRect := False;
  FModalResult := mrNone;
  FIsModal := False;
  FOnResize := nil;
  FOnMouseDown := nil;
  FOnMouseUp := nil;
  FOnMouseMove := nil;
  FOnKey := nil;
  FOnClose := nil;
  FOnDropEnter := nil;
  FOnDropOver := nil;
  FOnDropLeave := nil;
  FOnDropData := nil;
  FOnPopupDismiss := nil;
  FExtendedClientArea := False;
  FillByte(FWindowControlsInset, SizeOf(FWindowControlsInset), 0);
  FOnControlsInsetChanged := nil;

  if (Width > 0) and (Height > 0) then
  begin
    FPixelBuffer := GetMem(Width * Height * 4);
    FillByte(FPixelBuffer^, Width * Height * 4, 0);
    FCanvas := TFtCanvasCPU.Create(FPixelBuffer, Width, Height);
  end
  else
  begin
    FPixelBuffer := nil;
    FCanvas := nil;
  end;

  if not Assigned(GWindows) then
    GWindows := TList<Pointer>.Create();
  GWindows.Add(Pointer(Self));
  GActiveWindow := Self;
end;

destructor TFtCustomWindow.Destroy();
var
  idx: Int32;
begin
  if Assigned(GWindows) then
  begin
    idx := GWindows.IndexOf(Pointer(Self));
    if idx >= 0 then
      GWindows.Delete(idx);
    if GActiveWindow = Self then
    begin
      if GWindows.Count > 0 then
        GActiveWindow := TFtCustomWindow(GWindows[GWindows.Count - 1])
      else
        GActiveWindow := nil;
    end;
  end;

  if GGrabbedPopup = Self then
    GGrabbedPopup := nil;
  if GGrabbedPopupWindow() = Self then
    SetGGrabbedPopupWindow(nil);

  if Assigned(FCanvas) then
    FCanvas := nil;
  if Assigned(FPixelBuffer) then
  begin
    FreeMem(FPixelBuffer);
    FPixelBuffer := nil;
  end;

  inherited Destroy();
end;

function TFtCustomWindow.GetElementType(): string;
begin
  Result := 'window';
end;

procedure TFtCustomWindow.OnThemeChanged();
begin
  InvalidateStyle();
  Invalidate();
end;

procedure TFtCustomWindow.OnStyleSheetChanged();
begin
  InvalidateStyle();
  Invalidate();
end;

function TFtCustomWindow.GetScreenWidth(): Int32;
begin
  Result := 1920;
end;

function TFtCustomWindow.GetScreenHeight(): Int32;
begin
  Result := 1080;
end;

function TFtCustomWindow.GetWindowOpacity(): Float64;
begin
  Result := FWindowOpacity;
end;

function TFtCustomWindow.GetBackgroundOpacity(): Float64;
begin
  Result := FBackgroundOpacity;
end;

function TFtCustomWindow.GetBackgroundBlur(): Boolean;
begin
  Result := FBackgroundBlur;
end;

procedure TFtCustomWindow.Show();
var
  i: Int32;
begin
  if not Assigned(GWindows) then
    GWindows := TList<Pointer>.Create();
  if GWindows.IndexOf(Pointer(Self)) < 0 then
    GWindows.Add(Pointer(Self));
  if Assigned(FRootLayout) then
    FRootLayout.UpdateLayout();
  if Assigned(Children) then
    for i := 0 to Children.Count - 1 do
      if TFtWidget(Children[i]) <> FRootLayout then
        TFtWidget(Children[i]).UpdateLayout();
  FVisible := True;
  Invalidate();
end;

procedure TFtCustomWindow.Hide();
begin
  FVisible := False;
end;

procedure TFtCustomWindow.SetVisible(AValue: Boolean);
begin
  if FVisible = AValue then Exit;
  if AValue then
    Show()
  else
    Hide();
end;

procedure TFtCustomWindow.Repaint();
var
  st: TFtWidgetStyle;
  isPartial: Boolean;
  dirtyX, dirtyY, dirtyW, dirtyH: Int32;
  isTranslucent: Boolean;
  effBgA: Float64;
  bgRadius: Float64;
  rowY: Int32;
begin
  if (Width <= 0) or (Height <= 0) or not Assigned(FCanvas) then Exit;

  FNeedsRepaint := False;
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

  st := GetResolvedStyle();
  bgRadius := 0.0;
  if st.HasBorderRadius and (st.BorderRadius > 0.0) then
    bgRadius := st.BorderRadius;

  // A rounded background leaves its corners unpainted, which only works if the
  // surface starts transparent, so a radius makes the window translucent too.
  isTranslucent := ((FBackgroundOpacity < 0.999) or (st.HasBgColor and (st.BgColor.A < 0.999)) or
                    (bgRadius > 0.0) or
                    (FWindowType in [ftwtPopupMenu, ftwtDropdownMenu, ftwtTooltip]));

  if isPartial then
  begin
    FHasDirtyRect := False;
    FFullRepaint := False;

    if (dirtyW <= 0) or (dirtyH <= 0) then Exit;

    if isTranslucent and Assigned(FPixelBuffer) then
    begin
      for rowY := dirtyY to dirtyY + dirtyH - 1 do
        FillByte((PByte(FPixelBuffer) + (rowY * Width + dirtyX) * 4)^, dirtyW * 4, 0);
    end;

    FCanvas.ResetAllClipping();
    FCanvas.PushClipRect(dirtyX, dirtyY, dirtyW, dirtyH);
    try
      if not (FWindowType in [ftwtPopupMenu, ftwtDropdownMenu, ftwtTooltip]) then
      begin
        if st.HasBgColor then
        begin
          effBgA := st.BgColor.A * FBackgroundOpacity;
          if bgRadius > 0.0 then
            FCanvas.DrawRoundedRect(0, 0, Width, Height, bgRadius,
                                    st.BgColor.R, st.BgColor.G, st.BgColor.B, effBgA)
          else
            FCanvas.DrawRect(0, 0, Width, Height, st.BgColor.R, st.BgColor.G, st.BgColor.B, effBgA);
        end
        else
          FtGetTheme().DrawWindowBackground(FCanvas, Width, Height, FBackgroundOpacity, bgRadius);
      end;
      Self.Draw(FCanvas);
    finally
      FCanvas.ResetAllClipping();
    end;
  end
  else
  begin
    FHasDirtyRect := False;
    FFullRepaint := False;

    if isTranslucent and Assigned(FPixelBuffer) then
      FillByte(FPixelBuffer^, Width * Height * 4, 0);

    FCanvas.ResetAllClipping();
    if not (FWindowType in [ftwtPopupMenu, ftwtDropdownMenu, ftwtTooltip]) then
    begin
      if st.HasBgColor then
      begin
        effBgA := st.BgColor.A * FBackgroundOpacity;
        if bgRadius > 0.0 then
          FCanvas.DrawRoundedRect(0, 0, Width, Height, bgRadius,
                                  st.BgColor.R, st.BgColor.G, st.BgColor.B, effBgA)
        else
          FCanvas.DrawRect(0, 0, Width, Height, st.BgColor.R, st.BgColor.G, st.BgColor.B, effBgA);
      end
      else
        FtGetTheme().DrawWindowBackground(FCanvas, Width, Height, FBackgroundOpacity, bgRadius);
    end;
    Self.Draw(FCanvas);
  end;
end;

procedure TFtCustomWindow.Resize(NewW, NewH: Int32; AApplyToBackend: Boolean = True);
var
  i: Int32;
begin
  if (NewW <= 0) or (NewH <= 0) then Exit;
  if (Width = NewW) and (Height = NewH) then Exit;

  Width := NewW;
  Height := NewH;
  if Assigned(FMainMenu) then
    FMainMenu.Width := Width;

  if Assigned(FCanvas) then
    FCanvas := nil;
  if Assigned(FPixelBuffer) then
  begin
    FreeMem(FPixelBuffer);
    FPixelBuffer := nil;
  end;

  FPixelBuffer := GetMem(Width * Height * 4);
  FillByte(FPixelBuffer^, Width * Height * 4, 0);
  FCanvas := TFtCanvasCPU.Create(FPixelBuffer, Width, Height);

  if Assigned(FRootLayout) then
  begin
    FRootLayout.SetBounds(0, 0, Width, Height);
    FRootLayout.UpdateLayout();
  end;

  if Assigned(Children) then
    for i := 0 to Children.Count - 1 do
      if TFtWidget(Children[i]) <> FRootLayout then
        TFtWidget(Children[i]).UpdateLayout();

  DoResize(Width, Height);

  Invalidate();
end;

procedure TFtCustomWindow.SetSize(AW, AH: Int32);
begin
  Resize(AW, AH, True);
end;

procedure TFtCustomWindow.SetRootLayout(ALayout: TFtWidget);
begin
  FRootLayout := ALayout;
  if Assigned(FRootLayout) then
  begin
    FRootLayout.SetBounds(0, 0, Width, Height);
    FRootLayout.UpdateLayout();
  end;
  Invalidate();
end;

procedure TFtCustomWindow.SetLayout(ALayout: TFtWidget);
begin
  SetRootLayout(ALayout);
end;

procedure TFtCustomWindow.Close();
var
  idx: Int32;
begin
  Hide();
  if FIsModal then
  begin
    FModalResult := mrCancel;
    if GModalWindow = Self then
      GModalWindow := nil;
  end
  else if FWindowType in [ftwtNormal, ftwtDialog] then
  begin
    if Assigned(GWindows) then
    begin
      idx := GWindows.IndexOf(Pointer(Self));
      if idx >= 0 then
        GWindows.Delete(idx);
      if GActiveWindow = Self then
      begin
        if GWindows.Count > 0 then
          GActiveWindow := TFtCustomWindow(GWindows[GWindows.Count - 1])
        else
          GActiveWindow := nil;
      end;
    end;
  end;
end;

function TFtCustomWindow.ShowModal(): Int32;
var
  prevModal: TFtCustomWindow;
begin
  prevModal := GModalWindow;
  FModalResult := mrNone;
  SetIsModal(True);
  GModalWindow := Self;
  Show();
  BringToFront();
  while (FModalResult = mrNone) and Visible do
  begin
    if Assigned(GProcessEventsProc) then
      GProcessEventsProc();
    FtSleep(5);
  end;
  SetIsModal(False);
  GModalWindow := prevModal;
  if Assigned(prevModal) then
    prevModal.BringToFront()
  else if Assigned(GActiveWindow) and (GActiveWindow <> Self) then
    GActiveWindow.BringToFront();
  Result := FModalResult;
end;

procedure TFtCustomWindow.DoResize(ANewWidth, ANewHeight: Int32);
begin
  if Assigned(FOnResize) then
    FOnResize(Self, ANewWidth, ANewHeight);
end;

procedure TFtCustomWindow.DoMouseDown(AX, AY, AButton: Int32);
begin
  if Assigned(FOnMouseDown) then
    FOnMouseDown(Self, AX, AY, AButton);
end;

procedure TFtCustomWindow.DoMouseUp(AX, AY, AButton: Int32);
begin
  if Assigned(FOnMouseUp) then
    FOnMouseUp(Self, AX, AY, AButton);
end;

procedure TFtCustomWindow.DoMouseMove(AX, AY: Int32);
begin
  if Assigned(FOnMouseMove) then
    FOnMouseMove(Self, AX, AY);
end;

procedure TFtCustomWindow.DoKey(AKey: UInt32; AIsDown: Boolean);
begin
  if Assigned(FOnKey) then
    FOnKey(Self, AKey, AIsDown);
end;

function TFtCustomWindow.DoClose(): Boolean;
begin
  if Assigned(FOnClose) then
    Result := FOnClose(Self)
  else
    Result := True;
end;

procedure TFtCustomWindow.DoPopupDismiss();
begin
  if Assigned(FOnPopupDismiss) then
    FOnPopupDismiss(Self);
end;

function TFtCustomWindow.DoDropEnter(AX, AY: Int32; const AMimeTypes: string; AActions: Int32): TFtDropAction;
begin
  if Assigned(FOnDropEnter) then
    Result := FOnDropEnter(Self, AX, AY, AMimeTypes, AActions)
  else
    Result := ftdaNone;
end;

function TFtCustomWindow.DoDropOver(AX, AY: Int32; AState: UInt32; APreferredAction: TFtDropAction): TFtDropAction;
begin
  if Assigned(FOnDropOver) then
    Result := FOnDropOver(Self, AX, AY, AState, APreferredAction)
  else
    Result := ftdaNone;
end;

procedure TFtCustomWindow.DoDropLeave();
begin
  if Assigned(FOnDropLeave) then
    FOnDropLeave(Self);
end;

function TFtCustomWindow.DoDropData(AX, AY: Int32; AAction: TFtDropAction; AState: UInt32; const AMimeType, AData: string): Boolean;
begin
  if Assigned(FOnDropData) then
    Result := FOnDropData(Self, AX, AY, AAction, AState, AMimeType, AData)
  else
    Result := False;
end;

procedure TFtCustomWindow.DoControlsInsetChanged(const AInset: TFtWindowControlsInset);
begin
  FWindowControlsInset := AInset;
  if Assigned(FOnControlsInsetChanged) then
    FOnControlsInsetChanged(Self, AInset);
end;

procedure TFtCustomWindow.MouseDown(AX, AY: Int32; AButton: Int32);
begin
  inherited MouseDown(AX, AY, AButton);
  DoMouseDown(AX, AY, AButton);
end;

procedure TFtCustomWindow.MouseUp(AX, AY: Int32; AButton: Int32);
begin
  inherited MouseUp(AX, AY, AButton);
  DoMouseUp(AX, AY, AButton);
end;

procedure TFtCustomWindow.MouseMove(AX, AY: Int32);
begin
  inherited MouseMove(AX, AY);
  DoMouseMove(AX, AY);
end;

procedure TFtCustomWindow.KeyDown(AKeySym: UInt32; AState: UInt32; const AChar: string);
begin
  inherited KeyDown(AKeySym, AState, AChar);
  DoKey(AKeySym, True);
end;

procedure TFtCustomWindow.KeyUp(AKeySym: UInt32; AState: UInt32);
begin
  inherited KeyUp(AKeySym, AState);
  DoKey(AKeySym, False);
end;

procedure TFtCustomWindow.SetPosition(NewX, NewY: Int32);
begin
  X := NewX;
  Y := NewY;
end;

procedure TFtCustomWindow.GetPosition(out OutX, OutY: Int32);
begin
  OutX := X;
  OutY := Y;
end;

function TFtCustomWindow.ClientToScreen(AX, AY: Int32): TPoint;
begin
  Result.X := X + AX;
  Result.Y := Y + AY;
end;

function TFtCustomWindow.ScreenToClient(AX, AY: Int32): TPoint;
begin
  Result.X := AX - X;
  Result.Y := AY - Y;
end;

procedure TFtCustomWindow.SetTitle(const ATitle: string);
begin
  FTitle := ATitle;
end;

procedure TFtCustomWindow.SetWindowClass(const AValue: string);
begin
  FWindowClass := AValue;
end;

procedure TFtCustomWindow.SetBorderless(ABorderless: Boolean);
begin
  FBorderless := ABorderless;
end;

procedure TFtCustomWindow.SetSkipTaskbar(ASkip: Boolean);
begin
  FSkipTaskbar := ASkip;
end;

procedure TFtCustomWindow.SetWindowType(AType: TFtWindowType);
begin
  FWindowType := AType;
end;

procedure TFtCustomWindow.SetStrutPartial(ALeft, ARight, ATop, ABottom: UInt32;
                                    ALeftStartY, ALeftEndY, ARightStartY, ARightEndY,
                                    ATopStartX, ATopEndX, ABottomStartX, ABottomEndX: UInt32);
begin
  // Platform backend overrides this
end;

procedure TFtCustomWindow.SetIsModal(AValue: Boolean);
begin
  FIsModal := AValue;
end;

procedure TFtCustomWindow.SetWindowOpacity(AOpacity: Float64);
begin
  if AOpacity < 0.0 then AOpacity := 0.0;
  if AOpacity > 1.0 then AOpacity := 1.0;
  if FWindowOpacity <> AOpacity then
  begin
    FWindowOpacity := AOpacity;
    Invalidate();
  end;
end;

procedure TFtCustomWindow.SetOpacity(AValue: Float64);
begin
  inherited SetOpacity(AValue);
  SetWindowOpacity(AValue);
end;

procedure TFtCustomWindow.SetBackgroundOpacity(AValue: Float64);
begin
  if AValue < 0.0 then AValue := 0.0;
  if AValue > 1.0 then AValue := 1.0;
  if FBackgroundOpacity <> AValue then
  begin
    FBackgroundOpacity := AValue;
    Invalidate();
  end;
end;

procedure TFtCustomWindow.SetBackgroundBlur(AValue: Boolean);
begin
  if FBackgroundBlur <> AValue then
  begin
    FBackgroundBlur := AValue;
    Invalidate();
  end;
end;

procedure TFtCustomWindow.SetExtendedClientArea(AValue: Boolean);
begin
  FExtendedClientArea := AValue;
end;

procedure TFtCustomWindow.SetHardwareAccelerated(AValue: Boolean);
begin
  // Overridden by GPU backends (e.g. TFtEGLWindow)
end;

procedure TFtCustomWindow.BeginWindowMove(const ARootX, ARootY: Int32);
begin
  // Handled by platform backend
end;

procedure TFtCustomWindow.BeginWindowResize(const ARootX, ARootY: Int32; const ADirection: Int32);
begin
  // Handled by platform backend
end;

function TFtCustomWindow.BeginDragUris(const AUris: string; AAllowedActions: Int32): Int32;
begin
  Result := 0;
end;

procedure TFtCustomWindow.OnWindowControlsInsetChanged();
begin
  DoControlsInsetChanged(FWindowControlsInset);
  Invalidate();
end;

procedure TFtCustomWindow.BringToFront();
begin
  if not (FWindowType in [ftwtPopupMenu, ftwtDropdownMenu, ftwtTooltip]) then
    GActiveWindow := Self;
end;

procedure TFtCustomWindow.UpdateCursor();
begin
end;

procedure TFtCustomWindow.ClaimClipboard();
begin
end;

procedure TFtCustomWindow.ClaimPrimarySelection(const AText: string);
begin
end;

procedure TFtCustomWindow.ClearPrimarySelection();
begin
end;

function TFtCustomWindow.FetchClipboardText(): string;
begin
  Result := gClipboardText;
end;

function TFtCustomWindow.FetchPrimarySelectionText(): string;
begin
  Result := gPrimarySelectionText;
end;

procedure TFtCustomWindow.GrabInput();
begin
end;

procedure TFtCustomWindow.GrabPopupInput();
begin
  SetGGrabbedPopupWindow(Self);
end;

procedure TFtCustomWindow.DismissPopup();
var
  handler: TFtWindowPopupDismissEvent;
begin
  // Copy first: the handler is allowed to free this window, and reading the fields
  // after that would be a use-after-free.
  handler := FOnPopupDismiss;
  UngrabInput();
  if Assigned(handler) then
    handler(Self);
end;

procedure TFtCustomWindow.UngrabInput();
begin
  if GGrabbedPopupWindow() = Self then
    SetGGrabbedPopupWindow(nil);
end;

function TFtCustomWindow.GetNativeHandle(): Pointer;
begin
  Result := nil;
end;

procedure TFtCustomWindow.Invalidate();

  procedure InvalidateAllCaches(AWidget: TFtWidget);
  var
    i: Int32;
  begin
    if not Assigned(AWidget) then Exit;
    AWidget.InvalidateBackdropCache();
    for i := 0 to AWidget.Children.Count - 1 do
      InvalidateAllCaches(TFtWidget(AWidget.Children[i]));
  end;

begin
  FFullRepaint := True;
  FNeedsRepaint := True;
  InvalidateAllCaches(Self);
end;

procedure TFtCustomWindow.InvalidateRect(AX, AY, AW, AH: Int32);

  procedure CheckBlurredContainers(AWidget: TFtWidget; var x1, y1, x2, y2: Int32; var expanded: Boolean);
  var
    i: Int32;
    w: TFtWidget;
    bx1, by1, bx2, by2: Int32;
    intersects, strictlyInside: Boolean;
  begin
    if not Assigned(AWidget) or not AWidget.Visible then Exit;
    if AWidget.HasBackdropBlur() then
    begin
      bx1 := AWidget.X - 6;
      by1 := AWidget.Y - 6;
      bx2 := AWidget.X + AWidget.Width + 6;
      by2 := AWidget.Y + AWidget.Height + 6;
      intersects := (x1 < bx2) and (x2 > bx1) and (y1 < by2) and (y2 > by1);
      if intersects then
      begin
        strictlyInside := (x1 >= AWidget.X - 6) and (y1 >= AWidget.Y - 6) and
                          (x2 <= AWidget.X + AWidget.Width + 6) and (y2 <= AWidget.Y + AWidget.Height + 6);
        if not strictlyInside or not AWidget.IsBackdropCacheValid() then
        begin
          AWidget.InvalidateBackdropCache();
          if bx1 < x1 then begin x1 := bx1; expanded := True; end;
          if by1 < y1 then begin y1 := by1; expanded := True; end;
          if bx2 > x2 then begin x2 := bx2; expanded := True; end;
          if by2 > y2 then begin y2 := by2; expanded := True; end;
        end;
      end;
    end;
    for i := 0 to AWidget.Children.Count - 1 do
    begin
      w := TFtWidget(AWidget.Children[i]);
      CheckBlurredContainers(w, x1, y1, x2, y2, expanded);
    end;
  end;

var
  cx1, cy1, cx2, cy2: Int32;
  expanded: Boolean;
begin
  if not Visible or (Width <= 0) or (Height <= 0) then Exit;
  if (AW <= 0) or (AH <= 0) then Exit;

  cx1 := AX;
  cy1 := AY;
  cx2 := AX + AW;
  cy2 := AY + AH;
  if cx1 < 0 then cx1 := 0;
  if cy1 < 0 then cy1 := 0;
  if cx2 > Width then cx2 := Width;
  if cy2 > Height then cy2 := Height;
  if (cx2 <= cx1) or (cy2 <= cy1) then Exit;

  if FFullRepaint then
  begin
    FNeedsRepaint := True;
    Exit;
  end;

  if not FHasDirtyRect then
  begin
    FDirtyLeft := cx1;
    FDirtyTop := cy1;
    FDirtyRight := cx2;
    FDirtyBottom := cy2;
    FHasDirtyRect := True;
  end
  else
  begin
    if cx1 < FDirtyLeft then FDirtyLeft := cx1;
    if cy1 < FDirtyTop then FDirtyTop := cy1;
    if cx2 > FDirtyRight then FDirtyRight := cx2;
    if cy2 > FDirtyBottom then FDirtyBottom := cy2;
  end;

  repeat
    expanded := False;
    CheckBlurredContainers(Self, FDirtyLeft, FDirtyTop, FDirtyRight, FDirtyBottom, expanded);
  until not expanded;

  if FDirtyLeft < 0 then FDirtyLeft := 0;
  if FDirtyTop < 0 then FDirtyTop := 0;
  if FDirtyRight > Width then FDirtyRight := Width;
  if FDirtyBottom > Height then FDirtyBottom := Height;

  FNeedsRepaint := True;
end;

procedure TFtCustomWindow.WidgetDestroyed(AWidget: TFtWidget);
begin
  if FHoverWidget = AWidget then
    FHoverWidget := nil;
  if FPressedWidget = AWidget then
    FPressedWidget := nil;
  if FFocusedWidget = AWidget then
    FFocusedWidget := nil;
  if FMainMenu = AWidget then
    FMainMenu := nil;
  if FActivePopup = AWidget then
    FActivePopup := nil;
  if FRootLayout = AWidget then
    FRootLayout := nil;
  UpdateCursor();
  inherited WidgetDestroyed(AWidget);
end;

procedure TFtCustomWindow.RequestFocus(AWidget: TFtWidget);
begin
  SetFocusedWidget(AWidget);
end;

procedure TFtCustomWindow.SetFocusedWidget(AWidget: TFtWidget);
begin
  if AWidget = FFocusedWidget then Exit;
  if Assigned(FFocusedWidget) then
    FFocusedWidget.LostFocus();
  if Assigned(AWidget) and AWidget.CanFocus() then
  begin
    FFocusedWidget := AWidget;
    FFocusedWidget.GotFocus();
  end
  else
    FFocusedWidget := nil;
end;

procedure TFtCustomWindow.FocusNext(ABackward: Boolean = False);

  procedure CollectFocusable(AWidget: TFtWidget; AList: TList<TFtWidget>);
  var
    i: Int32;
    child: TFtWidget;
  begin
    if not AWidget.Visible then Exit;
    if AWidget.CanFocus() then
      AList.Add(AWidget);
    for i := 0 to AWidget.Children.Count - 1 do
    begin
      child := TFtWidget(AWidget.Children[i]);
      CollectFocusable(child, AList);
    end;
  end;

var
  list: TList<TFtWidget>;
  idx, nextIdx, cnt: Int32;
begin
  list := TList<TFtWidget>.Create();
  try
    CollectFocusable(Self, list);
    cnt := list.Count;
    if cnt = 0 then
    begin
      SetFocusedWidget(nil);
      Exit;
    end;

    idx := list.IndexOf(FFocusedWidget);
    if idx < 0 then
    begin
      if ABackward then
        nextIdx := cnt - 1
      else
        nextIdx := 0;
    end
    else
    begin
      if ABackward then
        nextIdx := (idx - 1 + cnt) mod cnt
      else
        nextIdx := (idx + 1) mod cnt;
    end;

    SetFocusedWidget(TFtWidget(list[nextIdx]));
  finally
    list := nil;
  end;
end;

procedure TFtCustomWindow.SetActivePopup(APopup: TFtWidget);
begin
  FActivePopup := APopup;
end;

procedure TFtCustomWindow.ClearActivePopup();
begin
  FActivePopup := nil;
end;

function FtCreateWindow(W, H: Int32; const Title: string = ''; AType: TFtWindowType = ftwtNormal): TFtCustomWindow;
begin
  if Assigned(GDefaultWindowFactory) then
    Result := GDefaultWindowFactory(W, H, Title)
  else
    Result := TFtCustomWindow.Create(W, H, Title);
  if AType <> ftwtNormal then
    Result.WindowType := AType;
end;

procedure FtRegisterWindowFactory(AFactory: TFtWindowFactory);
begin
  GDefaultWindowFactory := AFactory;
end;

function FtGetActiveWindow(): TFtCustomWindow;
begin
  Result := GActiveWindow;
end;

procedure FtSetActiveWindow(AWindow: TFtCustomWindow);
begin
  GActiveWindow := AWindow;
end;

procedure FtSetClipboardText(const AText: string);
begin
  gClipboardText := AText;
  if Assigned(GActiveWindow) then
    GActiveWindow.ClaimClipboard();
end;

function FtGetClipboardText(): string;
begin
  if Assigned(GActiveWindow) then
    Result := GActiveWindow.FetchClipboardText()
  else
    Result := gClipboardText;
end;

procedure FtClaimPrimarySelection(const AText: string);
begin
  gPrimarySelectionText := AText;
  if Assigned(GActiveWindow) then
    GActiveWindow.ClaimPrimarySelection(AText);
end;

procedure FtClearPrimarySelection();
begin
  gPrimarySelectionText := '';
  if Assigned(GActiveWindow) then
    GActiveWindow.ClearPrimarySelection();
end;

procedure FtSetSelectionLostHandler(AHandler: TFtSelectionLostHandler);
begin
  gOnPrimarySelectionLost := AHandler;
end;

procedure FtGrabMenuInput(AWindow: TFtCustomWindow);
begin
  if Assigned(AWindow) then
    AWindow.GrabInput();
end;

procedure FtUngrabMenuInput(AWindow: TFtCustomWindow);
begin
  if Assigned(AWindow) then
    AWindow.UngrabInput();
end;

initialization
  GBroadcaster := TFtWindowBroadcaster.Create();
  FtThemeManager().OnThemeChange := @GBroadcaster.HandleThemeChanged;
  FtGetStyleSheet().OnChange := @GBroadcaster.HandleStyleSheetChanged;

finalization
  if Assigned(GBroadcaster) then
    GBroadcaster := nil;
  if Assigned(GWindows) then
    GWindows := nil;

end.
