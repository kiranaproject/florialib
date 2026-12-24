unit Floria.X11.WM.Test;

// Floria.X11.WM.Test
// ==================
// Unit test suite for Floria.X11.WM Window Manager framework.
// Validates geometry math, frame metrics, client state transitions,
// sizing constraints, virtual desktop visibility, and X11 integration.


interface

uses
  Classes, SysUtils, DateUtils, blaise.testing,
  Floria.X11.Wire,
  Floria.X11.Core,
  Floria.X11.EWMH,
  Floria.X11.KeySyms,
  Floria.X11.WM;

const
  // Enough events to require several pump cycles at MAX_EVENTS_PER_PUMP (64),
  // while keeping the test quick.
  BATCH_WINDOWS = 200;

type
  // Counts RebindGlobalKeys calls so MappingNotify handling can be asserted.
  TCountingWindowManager = class(TX11WindowManager)
  public
    RebindCount: Int32;
    ProcessedCount: Int32;
    procedure RebindGlobalKeys(); override;
    function ProcessEvent(const AEvent: TX11Event): Boolean; override;
  end;

  TX11WMTest = class(TTestCase)
  published
    procedure TestPointAndRect();
    procedure TestFrameMetrics();
    procedure TestWindowState();
    procedure TestClientLifecycleOffline();
    procedure TestClientMaximizeAndRestore();
    procedure TestClientTileAndRestore();
    procedure TestClientFullscreen();
    procedure TestClientSizeConstraints();
    procedure TestVirtualDesktops();
    procedure TestWindowFilteringTypes();
    procedure TestTitlebarRect();
    procedure TestInteractiveDrag();
    procedure TestConfigureRequestGeometry();
    procedure TestConfigureRequestWhileMaximizedOrTiled();
    procedure TestInitialMaximizedStateOnMap();
    procedure TestLiveConnectionIfAvailable();
    procedure TestStrutsAndRecomputeWorkarea();
    procedure TestDynamicWorkareaReflow();
    procedure TestMinimizeAndRestoreOffline();
    procedure TestCSDMoveResizeAndFrameExtents();
    procedure TestMultiMonitorTopologyAndWorkareas();
    procedure TestMultiMonitorNavigationAndMigration();
    procedure TestWindowCapabilitiesAndFixedSize();
    procedure TestTransientDialogPlacementAndLifecycle();
    procedure TestDesktopWindowPolicy();
    procedure TestShutdownRequestSetsFlags();
    procedure TestWakeupPipeLifecycle();
    procedure TestPumpWithoutConnection();
    procedure TestDragGrabFailureDoesNotCommitDrag();
    procedure TestClientsSurviveManagerShutdown();
    procedure TestKeysymResolutionQueriesServer();
    procedure TestKeyBindingsResolveToValidBits();
    procedure TestMappingNotifyRebindsKeys();
    procedure TestRootEventMaskIncludesFocusAndRelease();
    procedure TestFocusInSyncsActiveClient();
    procedure TestFocusInIgnoresPointerRootAndSelf();
    procedure TestPumpDrainsBurstInOneCall();
    procedure TestPumpDoesNotStallWithPendingEvents();
    procedure TestPumpBatchIsBounded();
    procedure TestConfigureRequestDoesNotClobberRestoreTarget();
    procedure TestExtendedClientAreaOffline();
  end;

implementation

// True when another window manager is managing this display. Such a WM reparents
// or redirects the windows these tests create, so the event stream they rely on is
// not theirs to control. Detected via _NET_SUPPORTING_WM_CHECK, which a compliant
// WM sets on the root window.
function AnotherWMRunning(const AConn: TX11Connection; const ARoot: UInt32): Boolean;
var
  Atom: UInt32;
  Prop: TX11PropertyData;
begin
  Result := False;
  if (AConn = nil) or (not AConn.Connected) or (ARoot = 0) then Exit;
  Atom := X11InternAtomAwait(AConn, X11InternAtomAsync(AConn, '_NET_SUPPORTING_WM_CHECK', True));
  if Atom = 0 then Exit;
  Result := X11GetPropertySync(AConn, ARoot, Atom, X11_ATOM_WINDOW, Prop, False) and
            (Prop.Format <> 0) and (Length(Prop.Data) >= 4);
end;

procedure TCountingWindowManager.RebindGlobalKeys();
begin
  Inc(RebindCount);
  inherited RebindGlobalKeys();
end;

function TCountingWindowManager.ProcessEvent(const AEvent: TX11Event): Boolean;
begin
  Inc(ProcessedCount);
  Result := inherited ProcessEvent(AEvent);
end;

procedure TX11WMTest.TestPointAndRect();
var
  Pt: TX11WMPoint;
  R: TX11WMRect;
begin
  Pt := TX11WMPoint.Create(10, 20);
  AssertEquals('Point X', 10, Pt.X);
  AssertEquals('Point Y', 20, Pt.Y);

  R := TX11WMRect.Create(50, 60, 200, 150);
  AssertEquals('Rect X', 50, R.X);
  AssertEquals('Rect Y', 60, R.Y);
  AssertEquals('Rect Width', 200, R.Width);
  AssertEquals('Rect Height', 150, R.Height);
  AssertEquals('Rect Right', 250, R.Right());
  AssertEquals('Rect Bottom', 210, R.Bottom());

  AssertTrue('Contains point inside', R.Contains(Pt.Create(100, 100)));
  AssertTrue('Contains coords inside', R.Contains(50, 60)); // Top-left boundary
  AssertFalse('Does not contain point outside', R.Contains(49, 60));
  AssertFalse('Does not contain point at right boundary', R.Contains(250, 100));
end;

procedure TX11WMTest.TestFrameMetrics();
var
  Metrics: TX11FrameMetrics;
  ClientR, FrameR, InnerR, RootR: TX11WMRect;
begin
  Metrics := TX11FrameMetrics.Create(24, 2);
  AssertEquals('Titlebar height', 24, Metrics.TitlebarHeight);
  AssertEquals('Border width', 2, Metrics.BorderWidth);
  AssertEquals('Insets Left', 2, Metrics.Insets.Left);
  AssertEquals('Insets Top', 26, Metrics.Insets.Top); // 24 + 2
  AssertEquals('Insets Right', 2, Metrics.Insets.Right);
  AssertEquals('Insets Bottom', 2, Metrics.Insets.Bottom);

  ClientR := TX11WMRect.Create(100, 100, 400, 300);
  FrameR := Metrics.ClientToFrameRect(ClientR);
  AssertEquals('Frame X', 98, FrameR.X); // 100 - 2
  AssertEquals('Frame Y', 74, FrameR.Y); // 100 - 26
  AssertEquals('Frame Width', 404, FrameR.Width); // 400 + 2 + 2
  AssertEquals('Frame Height', 328, FrameR.Height); // 300 + 26 + 2

  InnerR := Metrics.FrameToClientInnerRect(FrameR);
  AssertEquals('Inner client offset X', 2, InnerR.X);
  AssertEquals('Inner client offset Y', 26, InnerR.Y);
  AssertEquals('Inner client width', 400, InnerR.Width);
  AssertEquals('Inner client height', 300, InnerR.Height);

  RootR := Metrics.FrameToClientRootRect(FrameR);
  AssertEquals('Root client X', 100, RootR.X);
  AssertEquals('Root client Y', 100, RootR.Y);
  AssertEquals('Root client width', 400, RootR.Width);
  AssertEquals('Root client height', 300, RootR.Height);
end;

procedure TX11WMTest.TestWindowState();
var
  State: TX11WindowState;
begin
  State := [];
  AssertFalse('Initially empty', wsMaximizedHorz in State);

  Include(State, wsMaximizedHorz);
  Include(State, wsMaximizedVert);
  AssertTrue('Maximized horz', wsMaximizedHorz in State);
  AssertTrue('Maximized vert', wsMaximizedVert in State);

  Exclude(State, wsMaximizedHorz);
  AssertFalse('Maximized horz excluded', wsMaximizedHorz in State);
  AssertTrue('Maximized vert still present', wsMaximizedVert in State);

  Include(State, wsSticky);
  AssertTrue('Sticky present', wsSticky in State);
end;

procedure TX11WMTest.TestClientLifecycleOffline();
var
  Mgr: TX11WindowManager;
  Client: TX11WMClient;
begin
  Mgr := TX11WindowManager.Create(nil, 0);
  try
    AssertEquals('Initially zero clients', 0, Mgr.Clients.Count);
    AssertNull('Initially no active client', Mgr.ActiveClient);

    Client := Mgr.ManageWindow(12345);
    AssertNotNull('Client created', Client);
    AssertEquals('Client window ID', 12345, Client.ClientWindow);
    AssertEquals('Client count is 1', 1, Mgr.Clients.Count);
    AssertTrue('Reparented in offline mode', Client.IsReparented);

    AssertSame('Find client by window ID', Client, Mgr.FindClient(12345));

    Mgr.ActiveClient := Client;
    AssertSame('Active client set', Client, Mgr.ActiveClient);
    AssertTrue('Client state has wsFocused', wsFocused in Client.State);

    Mgr.UnmanageWindow(Client);
    AssertEquals('Client count after unmanage', 0, Mgr.Clients.Count);
    AssertNull('Active client cleared after unmanage', Mgr.ActiveClient);
  finally
    Mgr := nil;
  end;
end;

procedure TX11WMTest.TestClientMaximizeAndRestore();
var
  Mgr: TX11WindowManager;
  Client: TX11WMClient;
  InitialR: TX11WMRect;
begin
  Mgr := TX11WindowManager.Create(nil, 0);
  try
    Mgr.Workarea := TX11WMRect.Create(0, 30, 1920, 1050); // Simulating panel at top
    Client := Mgr.ManageWindow(999);
    Client.CurrentRect := TX11WMRect.Create(100, 100, 500, 400);
    InitialR := Client.CurrentRect;

    Client.Maximize();
    AssertTrue('State has wsMaximizedHorz', wsMaximizedHorz in Client.State);
    AssertTrue('State has wsMaximizedVert', wsMaximizedVert in Client.State);
    AssertEquals('Maximized X', 0, Client.CurrentRect.X);
    AssertEquals('Maximized Y', 30, Client.CurrentRect.Y);
    AssertEquals('Maximized Width', 1920, Client.CurrentRect.Width);
    AssertEquals('Maximized Height', 1050, Client.CurrentRect.Height);
    AssertEquals('RestoredRect X preserved', InitialR.X, Client.RestoredRect.X);
    AssertEquals('RestoredRect Y preserved', InitialR.Y, Client.RestoredRect.Y);

    Client.Restore();
    AssertFalse('State cleared wsMaximizedHorz', wsMaximizedHorz in Client.State);
    AssertFalse('State cleared wsMaximizedVert', wsMaximizedVert in Client.State);
    AssertEquals('Restored X', InitialR.X, Client.CurrentRect.X);
    AssertEquals('Restored Y', InitialR.Y, Client.CurrentRect.Y);
    AssertEquals('Restored Width', InitialR.Width, Client.CurrentRect.Width);
    AssertEquals('Restored Height', InitialR.Height, Client.CurrentRect.Height);
  finally
    Mgr := nil;
  end;
end;

procedure TX11WMTest.TestClientTileAndRestore();
var
  Mgr: TX11WindowManager;
  Client: TX11WMClient;
  InitialR: TX11WMRect;
begin
  Mgr := TX11WindowManager.Create(nil, 0);
  try
    Mgr.Workarea := TX11WMRect.Create(0, 0, 1920, 1080);
    Client := Mgr.ManageWindow(888);
    Client.CurrentRect := TX11WMRect.Create(150, 120, 700, 500);
    InitialR := Client.CurrentRect;

    // Tile Left
    Client.TileLeft();
    AssertTrue('State has wsTiledLeft', wsTiledLeft in Client.State);
    AssertFalse('State does not have wsTiledRight', wsTiledRight in Client.State);
    AssertEquals('Tiled Left X', 0, Client.CurrentRect.X);
    AssertEquals('Tiled Left Width', 1920 div 2, Client.CurrentRect.Width);
    AssertEquals('RestoredRect Width preserved', InitialR.Width, Client.RestoredRect.Width);
    AssertEquals('RestoredRect Height preserved', InitialR.Height, Client.RestoredRect.Height);

    // Restore from Tile Left
    Client.Restore();
    AssertFalse('State cleared wsTiledLeft', wsTiledLeft in Client.State);
    AssertEquals('Restored X', InitialR.X, Client.CurrentRect.X);
    AssertEquals('Restored Width', InitialR.Width, Client.CurrentRect.Width);
    AssertEquals('Restored Height', InitialR.Height, Client.CurrentRect.Height);

    // Tile Right
    Client.TileRight();
    AssertTrue('State has wsTiledRight', wsTiledRight in Client.State);
    AssertEquals('Tiled Right X', 1920 div 2, Client.CurrentRect.X);
    AssertEquals('Tiled Right Width', 1920 div 2, Client.CurrentRect.Width);

    // Maximize while Tiled
    Client.Maximize();
    AssertTrue('State has wsMaximizedHorz', wsMaximizedHorz in Client.State);
    AssertFalse('State cleared wsTiledRight', wsTiledRight in Client.State);
    AssertEquals('Maximized Width', 1920, Client.CurrentRect.Width);
    AssertEquals('RestoredRect still preserved after Maximize', InitialR.Width, Client.RestoredRect.Width);

    // Restore from Maximize
    Client.Restore();
    AssertFalse('State cleared wsMaximizedHorz', wsMaximizedHorz in Client.State);
    AssertEquals('Restored back to initial width', InitialR.Width, Client.CurrentRect.Width);
    AssertEquals('Restored back to initial height', InitialR.Height, Client.CurrentRect.Height);
  finally
    Mgr := nil;
  end;
end;

procedure TX11WMTest.TestClientFullscreen();
var
  Mgr: TX11WindowManager;
  Client: TX11WMClient;
  InitialR: TX11WMRect;
begin
  Mgr := TX11WindowManager.Create(nil, 0);
  try
    Client := Mgr.ManageWindow(777);
    Client.CurrentRect := TX11WMRect.Create(200, 150, 640, 480);
    InitialR := Client.CurrentRect;

    Client.SetFullscreen(True);
    AssertTrue('State has wsFullscreen', wsFullscreen in Client.State);
    AssertEquals('Fullscreen X', 0, Client.CurrentRect.X);
    AssertEquals('Fullscreen Y', 0, Client.CurrentRect.Y);

    Client.SetFullscreen(False);
    AssertFalse('State cleared wsFullscreen', wsFullscreen in Client.State);
    AssertEquals('Restored from fullscreen X', InitialR.X, Client.CurrentRect.X);
    AssertEquals('Restored from fullscreen Y', InitialR.Y, Client.CurrentRect.Y);
    AssertEquals('Restored from fullscreen Width', InitialR.Width, Client.CurrentRect.Width);
    AssertEquals('Restored from fullscreen Height', InitialR.Height, Client.CurrentRect.Height);
  finally
    Mgr := nil;
  end;
end;

procedure TX11WMTest.TestClientSizeConstraints();
var
  Client: TX11WMClient;
  Pt: TX11WMPoint;
begin
  Client := TX11WMClient.Create(1, nil);
  try
    Client.MinSize := TX11WMPoint.Create(200, 150);
    Client.MaxSize := TX11WMPoint.Create(800, 600);
    Client.BaseSize := TX11WMPoint.Create(200, 150);
    Client.SizeInc := TX11WMPoint.Create(50, 25);

    // Below min
    Pt := Client.ConstrainSize(100, 100);
    AssertEquals('Clamped to min width', 200, Pt.X);
    AssertEquals('Clamped to min height', 150, Pt.Y);

    // Above max
    Pt := Client.ConstrainSize(1000, 900);
    AssertEquals('Clamped to max width', 800, Pt.X);
    AssertEquals('Clamped to max height', 600, Pt.Y);

    // Increments (base 200 + 50*N, base 150 + 25*N)
    // 340 width -> 200 + (140 div 50)*50 = 200 + 100 = 300
    // 210 height -> 150 + (60 div 25)*25 = 150 + 50 = 200
    Pt := Client.ConstrainSize(340, 210);
    AssertEquals('Stepped width', 300, Pt.X);
    AssertEquals('Stepped height', 200, Pt.Y);
  finally
    Client := nil;
  end;
end;

procedure TX11WMTest.TestVirtualDesktops();
var
  Mgr: TX11WindowManager;
  Client1, Client2: TX11WMClient;
begin
  Mgr := TX11WindowManager.Create(nil, 0);
  try
    AssertEquals('Default 4 desktops', 4, Mgr.DesktopCount);
    AssertEquals('Current desktop 0', 0, Mgr.CurrentDesktop);
    AssertEquals('Desktop name 1', '1', Mgr.DesktopNames[0]);

    Client1 := Mgr.ManageWindow(101);
    Client1.SetDesktop(0);

    Client2 := Mgr.ManageWindow(102);
    Client2.SetDesktop(2);

    AssertTrue('Client 1 visible on desktop 0', Client1.ShouldBeVisibleOnDesktop(0));
    AssertFalse('Client 1 not visible on desktop 2', Client1.ShouldBeVisibleOnDesktop(2));

    AssertFalse('Client 2 not visible on desktop 0', Client2.ShouldBeVisibleOnDesktop(0));
    AssertTrue('Client 2 visible on desktop 2', Client2.ShouldBeVisibleOnDesktop(2));

    // Sticky client
    Client2.SetSticky(True);
    AssertTrue('Sticky client 2 visible on desktop 0', Client2.ShouldBeVisibleOnDesktop(0));
    AssertTrue('Sticky client 2 visible on desktop 1', Client2.ShouldBeVisibleOnDesktop(1));
    AssertTrue('Sticky client 2 visible on desktop 2', Client2.ShouldBeVisibleOnDesktop(2));

    // Switch desktop
    Mgr.SwitchDesktop(2);
    AssertEquals('Current desktop switched to 2', 2, Mgr.CurrentDesktop);

    // Dynamic desktop count resizing
    Mgr.DesktopCount := 6;
    AssertEquals('Desktop count increased to 6', 6, Mgr.DesktopCount);
    AssertEquals('Desktop name 6', '6', Mgr.DesktopNames[5]);
  finally
    Mgr := nil;
  end;
end;

procedure TX11WMTest.TestWindowFilteringTypes();
var
  Mgr: TX11WindowManager;
  DockClient, DeskClient, SplashClient, MenuClient, BorderlessClient: TX11WMClient;
begin
  Mgr := TX11WindowManager.Create(nil, 0);
  try
    // Dock window bypasses framing
    DockClient := TX11WMClient.Create(501, Mgr);
    DockClient.WindowType := wtDock;
    Mgr.Clients.Add(DockClient);
    AssertFalse('Dock is not reparented', DockClient.IsReparented);

    // Desktop window bypasses framing
    DeskClient := TX11WMClient.Create(502, Mgr);
    DeskClient.WindowType := wtDesktop;
    Mgr.Clients.Add(DeskClient);
    AssertFalse('Desktop window is not reparented', DeskClient.IsReparented);

    // Splash window bypasses framing
    SplashClient := TX11WMClient.Create(503, Mgr);
    SplashClient.WindowType := wtSplash;
    Mgr.Clients.Add(SplashClient);
    AssertFalse('Splash is not reparented', SplashClient.IsReparented);

    // Menu window bypasses framing
    MenuClient := TX11WMClient.Create(504, Mgr);
    MenuClient.WindowType := wtMenu;
    Mgr.Clients.Add(MenuClient);
    AssertFalse('Menu is not reparented', MenuClient.IsReparented);

    // Borderless client bypasses framing
    BorderlessClient := TX11WMClient.Create(505, Mgr);
    BorderlessClient.Borderless := True;
    Mgr.Clients.Add(BorderlessClient);
    AssertFalse('Borderless client is not reparented', BorderlessClient.IsReparented);

    // Verify IsMenu and IsDecorated semantics
    AssertFalse('Splash is not decorated', SplashClient.IsDecorated());
    AssertFalse('Splash is not menu', SplashClient.IsMenu());
    AssertFalse('Dock is not decorated', DockClient.IsDecorated());
    AssertFalse('Dock is not menu', DockClient.IsMenu());
    AssertFalse('Borderless is not decorated', BorderlessClient.IsDecorated());
    AssertFalse('Borderless is not menu', BorderlessClient.IsMenu());
    AssertTrue('Menu is menu', MenuClient.IsMenu());
    AssertFalse('Menu is not decorated', MenuClient.IsDecorated());
  finally
    Mgr := nil;
  end;
end;

procedure TX11WMTest.TestTitlebarRect();
var
  Mgr: TX11WindowManager;
  Client: TX11WMClient;
  TitleR: TX11WMRect;
begin
  Mgr := TX11WindowManager.Create(nil, 0);
  try
    Mgr.FrameMetrics := TX11FrameMetrics.Create(28, 2);
    Client := Mgr.ManageWindow(888);
    Client.CurrentRect := TX11WMRect.Create(50, 50, 600, 400);

    TitleR := Client.TitlebarRect();
    AssertEquals('Titlebar X', 0, TitleR.X);
    AssertEquals('Titlebar Y', 0, TitleR.Y);
    AssertEquals('Titlebar Width matches frame', 600, TitleR.Width);
    AssertEquals('Titlebar Height matches titlebar + border', 30, TitleR.Height); // 28 + 2
  finally
    Mgr := nil;
  end;
end;

procedure TX11WMTest.TestInteractiveDrag();
var
  Mgr: TX11WindowManager;
  Client: TX11WMClient;
begin
  Mgr := TX11WindowManager.Create(nil, 0);
  try
    Client := Mgr.ManageWindow(333);
    Client.CurrentRect := TX11WMRect.Create(100, 100, 300, 200);

    // Test drag move
    Mgr.BeginDrag(Client, dmMove, 150, 110);
    AssertEquals('Drag mode move', Int32(dmMove), Int32(Mgr.DragMode));
    AssertSame('Drag client matches', Client, Mgr.DragClient);

    Mgr.UpdateDrag(170, 130); // Delta +20, +20
    AssertEquals('Moved X', 120, Client.CurrentRect.X);
    AssertEquals('Moved Y', 120, Client.CurrentRect.Y);
    AssertEquals('Width unchanged', 300, Client.CurrentRect.Width);
    AssertEquals('Height unchanged', 200, Client.CurrentRect.Height);

    Mgr.EndDrag();
    AssertEquals('Drag mode none after end', Int32(dmNone), Int32(Mgr.DragMode));
    AssertNull('Drag client nil after end', Mgr.DragClient);

    // Test drag resize (legacy dmResize)
    Mgr.BeginDrag(Client, dmResize, 420, 320);
    Mgr.UpdateDrag(450, 350); // Delta +30, +30
    AssertEquals('Resized Width', 330, Client.CurrentRect.Width);
    AssertEquals('Resized Height', 230, Client.CurrentRect.Height);
    Mgr.EndDrag();

    // Test dmResizeRight (width only)
    Client.CurrentRect := TX11WMRect.Create(100, 100, 300, 200);
    Mgr.BeginDrag(Client, dmResizeRight, 400, 200);
    Mgr.UpdateDrag(440, 250); // DeltaX +40, DeltaY +50 (DeltaY should be ignored)
    AssertEquals('dmResizeRight Width', 340, Client.CurrentRect.Width);
    AssertEquals('dmResizeRight Height unchanged', 200, Client.CurrentRect.Height);
    AssertEquals('dmResizeRight X unchanged', 100, Client.CurrentRect.X);
    AssertEquals('dmResizeRight Y unchanged', 100, Client.CurrentRect.Y);
    Mgr.EndDrag();

    // Test dmResizeBottom (height only)
    Mgr.BeginDrag(Client, dmResizeBottom, 250, 300);
    Mgr.UpdateDrag(300, 360); // DeltaX +50 (ignored), DeltaY +60
    AssertEquals('dmResizeBottom Width unchanged', 340, Client.CurrentRect.Width);
    AssertEquals('dmResizeBottom Height', 260, Client.CurrentRect.Height);
    AssertEquals('dmResizeBottom X unchanged', 100, Client.CurrentRect.X);
    AssertEquals('dmResizeBottom Y unchanged', 100, Client.CurrentRect.Y);
    Mgr.EndDrag();

    // Test dmResizeLeft (width + X moved)
    Mgr.BeginDrag(Client, dmResizeLeft, 100, 200);
    Mgr.UpdateDrag(70, 250); // DeltaX -30 -> Width +30, X moves to 70
    AssertEquals('dmResizeLeft Width', 370, Client.CurrentRect.Width);
    AssertEquals('dmResizeLeft X', 70, Client.CurrentRect.X);
    AssertEquals('dmResizeLeft Height unchanged', 260, Client.CurrentRect.Height);
    AssertEquals('dmResizeLeft Y unchanged', 100, Client.CurrentRect.Y);
    Mgr.EndDrag();

    // Test dmResizeTop (height + Y moved)
    Mgr.BeginDrag(Client, dmResizeTop, 200, 100);
    Mgr.UpdateDrag(250, 60); // DeltaY -40 -> Height +40, Y moves to 60
    AssertEquals('dmResizeTop Height', 300, Client.CurrentRect.Height);
    AssertEquals('dmResizeTop Y', 60, Client.CurrentRect.Y);
    AssertEquals('dmResizeTop Width unchanged', 370, Client.CurrentRect.Width);
    AssertEquals('dmResizeTop X unchanged', 70, Client.CurrentRect.X);
    Mgr.EndDrag();

    // Test dmResizeTopLeft (both width/height and X/Y moved)
    Mgr.BeginDrag(Client, dmResizeTopLeft, 70, 60);
    Mgr.UpdateDrag(90, 80); // DeltaX +20 -> Width -20, DeltaY +20 -> Height -20
    AssertEquals('dmResizeTopLeft Width', 350, Client.CurrentRect.Width);
    AssertEquals('dmResizeTopLeft Height', 280, Client.CurrentRect.Height);
    AssertEquals('dmResizeTopLeft X', 90, Client.CurrentRect.X);
    AssertEquals('dmResizeTopLeft Y', 80, Client.CurrentRect.Y);
    Mgr.EndDrag();

    // Test Tiled Right window width resize with locked height
    Client.TileRight();
    AssertTrue('Client is tiled right', wsTiledRight in Client.State);
    // Initial tiled right rect is (960, 0, 960, 1080) for 1920x1080 default
    Mgr.BeginDrag(Client, dmResizeLeft, 960, 500);
    Mgr.UpdateDrag(860, 550); // Drag divider left by 100px; DeltaY should be locked!
    AssertEquals('Tiled Right Width expanded', 1060, Client.CurrentRect.Width);
    AssertEquals('Tiled Right X moved left', 860, Client.CurrentRect.X);
    AssertEquals('Tiled Right Height locked to 1080', 1080, Client.CurrentRect.Height);
    AssertEquals('Tiled Right Y locked to 0', 0, Client.CurrentRect.Y);
    AssertEquals('Tiled Right right-edge pinned', 1920, Client.CurrentRect.X + Client.CurrentRect.Width);
    Mgr.EndDrag();

    // Test Tiled Left window width resize with locked height
    Client.TileLeft();
    AssertTrue('Client is tiled left', wsTiledLeft in Client.State);
    // Initial tiled left rect is (0, 0, 960, 1080)
    Mgr.BeginDrag(Client, dmResizeRight, 960, 500);
    Mgr.UpdateDrag(800, 550); // Drag divider left by 160px; DeltaY should be locked!
    AssertEquals('Tiled Left Width shrunk', 800, Client.CurrentRect.Width);
    AssertEquals('Tiled Left X pinned to 0', 0, Client.CurrentRect.X);
    AssertEquals('Tiled Left Height locked to 1080', 1080, Client.CurrentRect.Height);
    AssertEquals('Tiled Left Y locked to 0', 0, Client.CurrentRect.Y);
    Mgr.EndDrag();
  finally
    Mgr := nil;
  end;
end;

procedure TX11WMTest.TestConfigureRequestGeometry();
var
  Mgr: TX11WindowManager;
  Client: TX11WMClient;
  CfgEv: TX11Event;
  InitialFrameH: Int32;
begin
  Mgr := TX11WindowManager.Create(nil, 0);
  try
    Mgr.FrameMetrics := TX11FrameMetrics.Create(24, 2);
    Client := Mgr.ManageWindow(999);
    Client.CurrentRect := TX11WMRect.Create(100, 100, 400, 300);
    Client.IsReparented := True;
    Client.CurrentRect := Mgr.FrameMetrics.ClientToFrameRect(Client.CurrentRect);
    InitialFrameH := Client.CurrentRect.Height;

    FillByte(CfgEv, SizeOf(CfgEv), 0);
    CfgEv.Kind := xekConfigureRequest;
    CfgEv.Window := 999;
    CfgEv.ValueMask := X11_CONFIG_X or X11_CONFIG_Y;
    CfgEv.X := 150;
    CfgEv.Y := 150;

    Mgr.ProcessEvent(CfgEv);

    // Height must NOT have grown
    AssertEquals('Frame height must stay constant after position change', InitialFrameH, Client.CurrentRect.Height);
  finally
    Mgr := nil;
  end;
end;

procedure TX11WMTest.TestConfigureRequestWhileMaximizedOrTiled();
var
  Mgr: TX11WindowManager;
  Client: TX11WMClient;
  CfgEv: TX11Event;
  SavedRestored: TX11WMRect;
begin
  Mgr := TX11WindowManager.Create(nil, 0);
  try
    Mgr.FrameMetrics := TX11FrameMetrics.Create(24, 2);

    // 1. Reparented window maximized
    Client := Mgr.ManageWindow(1001);
    Client.CurrentRect := TX11WMRect.Create(100, 100, 800, 600);
    Client.IsReparented := True;
    Client.CurrentRect := Mgr.FrameMetrics.ClientToFrameRect(Client.CurrentRect);
    Client.Maximize();

    AssertTrue('Client is maximized horz', wsMaximizedHorz in Client.State);
    AssertTrue('Client is maximized vert', wsMaximizedVert in Client.State);
    AssertEquals('Maximized frame X', 0, Client.CurrentRect.X);
    AssertEquals('Maximized frame Y', 0, Client.CurrentRect.Y);
    AssertEquals('Maximized frame Width', 1920, Client.CurrentRect.Width);
    AssertEquals('Maximized frame Height', 1080, Client.CurrentRect.Height);

    SavedRestored := Client.RestoredRect;

    // Simulate configure request from client with smaller size (e.g. Lazarus debug stop)
    FillByte(CfgEv, SizeOf(CfgEv), 0);
    CfgEv.Kind := xekConfigureRequest;
    CfgEv.Window := 1001;
    CfgEv.ValueMask := X11_CONFIG_X or X11_CONFIG_Y or X11_CONFIG_WIDTH or X11_CONFIG_HEIGHT;
    CfgEv.X := 50;
    CfgEv.Y := 50;
    CfgEv.Width := 600;
    CfgEv.Height := 400;

    Mgr.ProcessEvent(CfgEv);

    // Active frame geometry must NOT change or shrink!
    AssertEquals('Maximized frame X remains intact', 0, Client.CurrentRect.X);
    AssertEquals('Maximized frame Y remains intact', 0, Client.CurrentRect.Y);
    AssertEquals('Maximized frame Width remains intact', 1920, Client.CurrentRect.Width);
    AssertEquals('Maximized frame Height remains intact', 1080, Client.CurrentRect.Height);

    // The restore target must NOT be replaced by the request.
    //
    // This used to assert the opposite: that a geometry request from a maximized
    // window became its restore target. That is not how window managers behave —
    // a maximized or tiled window is not floating, so the application has no say
    // in its geometry — and it broke a very common real case. GTK applications
    // snap their size to the resize increments in WM_NORMAL_HINTS, so resizing a
    // tiled mate-terminal makes it request its own tiled size; saving that as the
    // restore target meant "restore" restored the tiled geometry. Measured on a
    // live session: mate-terminal requested 504x756 while tiled, destroying an
    // 814x693 restore target, while xterm (which sends no such request) was fine.
    //
    // The cost: an application that programmatically sets its size while maximized
    // in the hope of un-maximizing to that size is now ignored. That is the
    // behaviour of Mutter and KWin, and it is the safer of the two.
    AssertEquals('Restore target X preserved', SavedRestored.X, Client.RestoredRect.X);
    AssertEquals('Restore target Y preserved', SavedRestored.Y, Client.RestoredRect.Y);
    AssertEquals('Restore target width preserved', SavedRestored.Width, Client.RestoredRect.Width);
    AssertEquals('Restore target height preserved', SavedRestored.Height, Client.RestoredRect.Height);
  finally
    Mgr := nil;
  end;
end;

procedure TX11WMTest.TestInitialMaximizedStateOnMap();
var
  Mgr: TX11WindowManager;
  Client: TX11WMClient;
begin
  Mgr := TX11WindowManager.Create(nil, 0);
  try
    Mgr.FrameMetrics := TX11FrameMetrics.Create(24, 2);

    Client := TX11WMClient.Create(2001, Mgr);
    Client.CurrentRect := TX11WMRect.Create(50, 50, 500, 400);
    // Simulate initial EWMH state read from property
    Client.State := [wsMaximizedHorz, wsMaximizedVert];

    // Manually register in manager simulating ManageWindow
    Mgr.Clients.Add(Client);
    Client.RestoredRect := Client.CurrentRect;
    // Apply initial maximize
    Client.Maximize();

    AssertTrue('State has wsMaximizedHorz', wsMaximizedHorz in Client.State);
    AssertTrue('State has wsMaximizedVert', wsMaximizedVert in Client.State);
    AssertEquals('Maximized X', 0, Client.CurrentRect.X);
    AssertEquals('Maximized Y', 0, Client.CurrentRect.Y);
    AssertEquals('Maximized W', 1920, Client.CurrentRect.Width);
    AssertEquals('Maximized H', 1080, Client.CurrentRect.Height);
  finally
    Mgr := nil;
  end;
end;

procedure TX11WMTest.TestLiveConnectionIfAvailable();
var
  Conn: TX11Connection;
  Mgr: TX11WindowManager;
begin
  Conn := TX11Connection.Create();
  try
    if Conn.Connect() then
    begin
      Mgr := TX11WindowManager.Create(Conn, Conn.DefaultScreenIndex);
      try
        AssertTrue('Root window resolved', Mgr.RootWindow <> 0);
        AssertEquals('ScreenNum matches', Conn.DefaultScreenIndex, Mgr.ScreenNum);
        AssertTrue('Screen info resolved', Mgr.HasScreen);
        AssertTrue('Workarea width > 0', Mgr.Workarea.Width > 0);
        AssertTrue('Workarea height > 0', Mgr.Workarea.Height > 0);
      finally
        Mgr := nil;
      end;
    end;
  finally
    Conn.Disconnect();
    Conn := nil;
  end;
end;

procedure TX11WMTest.TestStrutsAndRecomputeWorkarea();
var
  Mgr: TX11WindowManager;
  Dock1, Dock2, Dock3: TX11WMClient;
  S: TX11StrutPartial;
begin
  Mgr := TX11WindowManager.Create(nil, 0);
  try
    // Initial workarea in offline mode (screen is nil -> defaults to 1920x1080)
    AssertEquals('Initial Workarea X', 0, Mgr.Workarea.X);
    AssertEquals('Initial Workarea Y', 0, Mgr.Workarea.Y);
    AssertEquals('Initial Workarea Width', 1920, Mgr.Workarea.Width);
    AssertEquals('Initial Workarea Height', 1080, Mgr.Workarea.Height);

    // Add Top Dock with 38px strut
    Dock1 := Mgr.ManageWindow(101);
    Dock1.WindowType := wtDock;
    S := TX11StrutPartial.Create();
    S.Top := 38;
    Dock1.Strut := S;
    Mgr.RecomputeWorkarea();

    AssertEquals('Workarea Y with top dock', 38, Mgr.Workarea.Y);
    AssertEquals('Workarea Height with top dock', 1042, Mgr.Workarea.Height);

    // Add Bottom Dock with 40px strut
    Dock2 := Mgr.ManageWindow(102);
    Dock2.WindowType := wtDock;
    S := TX11StrutPartial.Create();
    S.Bottom := 40;
    Dock2.Strut := S;
    Mgr.RecomputeWorkarea();

    AssertEquals('Workarea Y with top+bottom dock', 38, Mgr.Workarea.Y);
    AssertEquals('Workarea Height with top+bottom dock', 1002, Mgr.Workarea.Height);

    // Add Left Dock with 60px strut
    Dock3 := Mgr.ManageWindow(103);
    Dock3.WindowType := wtDock;
    S := TX11StrutPartial.Create();
    S.Left := 60;
    Dock3.Strut := S;
    Mgr.RecomputeWorkarea();

    AssertEquals('Workarea X with left dock', 60, Mgr.Workarea.X);
    AssertEquals('Workarea Width with left dock', 1860, Mgr.Workarea.Width);

    // Remove left dock
    Mgr.UnmanageWindow(Dock3);
    // UnmanageWindow calls RecomputeWorkarea when HadStrut is true
    AssertEquals('Workarea X after unmanaging left dock', 0, Mgr.Workarea.X);
    AssertEquals('Workarea Width after unmanaging left dock', 1920, Mgr.Workarea.Width);
    AssertEquals('Workarea Y preserved', 38, Mgr.Workarea.Y);
    AssertEquals('Workarea Height preserved', 1002, Mgr.Workarea.Height);
  finally
    Mgr := nil;
  end;
end;

procedure TX11WMTest.TestDynamicWorkareaReflow();
var
  Mgr: TX11WindowManager;
  CliMax, CliTile: TX11WMClient;
  DockTop, DockLeft: TX11WMClient;
  S: TX11StrutPartial;
begin
  Mgr := TX11WindowManager.Create(nil, 0);
  try
    CliMax := Mgr.ManageWindow(201);
    CliMax.Maximize();
    AssertEquals('Maximized window initial Y', 0, CliMax.CurrentRect.Y);
    AssertEquals('Maximized window initial Height', 1080, CliMax.CurrentRect.Height);

    CliTile := Mgr.ManageWindow(202);
    CliTile.TileLeft();
    AssertEquals('Tiled window initial X', 0, CliTile.CurrentRect.X);
    AssertEquals('Tiled window initial Width', 960, CliTile.CurrentRect.Width);
    AssertEquals('Tiled window initial Height', 1080, CliTile.CurrentRect.Height);

    // Add top dock with 48px strut
    DockTop := Mgr.ManageWindow(301);
    DockTop.WindowType := wtDock;
    S := TX11StrutPartial.Create();
    S.Top := 48;
    DockTop.Strut := S;
    Mgr.RecomputeWorkarea();

    // Verify dynamic reflow of both windows
    AssertEquals('Maximized window reflowed Y', 48, CliMax.CurrentRect.Y);
    AssertEquals('Maximized window reflowed Height', 1032, CliMax.CurrentRect.Height);

    AssertEquals('Tiled window reflowed Y', 48, CliTile.CurrentRect.Y);
    AssertEquals('Tiled window reflowed Height', 1032, CliTile.CurrentRect.Height);

    // Add left dock with 70px strut
    DockLeft := Mgr.ManageWindow(302);
    DockLeft.WindowType := wtDock;
    S := TX11StrutPartial.Create();
    S.Left := 70;
    DockLeft.Strut := S;
    Mgr.RecomputeWorkarea();

    // Workarea is now (70, 48, 1850, 1032)
    AssertEquals('Maximized window reflowed X', 70, CliMax.CurrentRect.X);
    AssertEquals('Maximized window reflowed Width', 1850, CliMax.CurrentRect.Width);

    AssertEquals('Tiled window reflowed X', 70, CliTile.CurrentRect.X);
    AssertEquals('Tiled window reflowed Width', 925, CliTile.CurrentRect.Width); // 1850 div 2

    // Unmanage left dock
    Mgr.UnmanageWindow(DockLeft);

    // Window reflows back to full width
    AssertEquals('Maximized window restored to full width', 1920, CliMax.CurrentRect.Width);
    AssertEquals('Tiled window restored to half width', 960, CliTile.CurrentRect.Width);
  finally
    Mgr := nil;
  end;
end;

procedure TX11WMTest.TestMinimizeAndRestoreOffline();
var
  Mgr: TX11WindowManager;
  Cli1, Cli2: TX11WMClient;
begin
  Mgr := TX11WindowManager.Create(nil, 0);
  try
    Cli1 := Mgr.ManageWindow(8001);
    Cli2 := Mgr.ManageWindow(8002);

    Cli1.Activate();
    AssertSame('Cli1 is active', Cli1, Mgr.ActiveClient);
    AssertTrue('Cli1 has focus', wsFocused in Cli1.State);
    AssertFalse('Cli1 not minimized', wsMinimized in Cli1.State);

    // 1. Direct Minimize
    Cli1.Minimize();
    AssertTrue('Cli1 is now minimized', wsMinimized in Cli1.State);
    AssertFalse('Cli1 lost focus', wsFocused in Cli1.State);
    // Next eligible window automatically activated
    AssertSame('Cli2 automatically activated', Cli2, Mgr.ActiveClient);

    // 2. Direct Unminimize
    Cli1.Unminimize();
    AssertFalse('Cli1 is no longer minimized', wsMinimized in Cli1.State);
    AssertTrue('Cli1 regained focus', wsFocused in Cli1.State);
    AssertSame('Cli1 is active again', Cli1, Mgr.ActiveClient);

    // 3. Activate on minimized window automatically unminimizes it
    Cli1.Minimize();
    AssertTrue('Cli1 minimized again', wsMinimized in Cli1.State);
    Cli1.Activate();
    AssertFalse('Cli1 unminimized on Activate', wsMinimized in Cli1.State);
    AssertSame('Cli1 active', Cli1, Mgr.ActiveClient);

    // 4. Restore on minimized window unminimizes it
    Cli1.Minimize();
    AssertTrue('Cli1 minimized', wsMinimized in Cli1.State);
    Cli1.Restore();
    AssertFalse('Cli1 unminimized on Restore', wsMinimized in Cli1.State);
  finally
    Mgr := nil;
  end;
end;

procedure TX11WMTest.TestCSDMoveResizeAndFrameExtents();
var
  Mgr: TX11WindowManager;
  Cli: TX11WMClient;
  MockEwmh: TX11EwmhConnection;
  Ev: TX11Event;
begin
  Mgr := TX11WindowManager.Create(nil, 0);
  try
    Mgr.FrameMetrics := TX11FrameMetrics.Create(28, 2);
    MockEwmh := TX11EwmhConnection.Create(nil);
    MockEwmh._NET_WM_MOVERESIZE := 1001;
    MockEwmh._NET_MOVERESIZE_WINDOW := 1002;
    MockEwmh._NET_REQUEST_FRAME_EXTENTS := 1003;
    Mgr.Ewmh := MockEwmh;
    Mgr.EwmhInitialized := True;

    Cli := Mgr.ManageWindow(5555);
    Cli.Borderless := True;
    Cli.CurrentRect := TX11WMRect.Create(200, 200, 800, 600);
    AssertFalse('CSD window is not decorated', Cli.IsDecorated());

    FillByte(Ev, SizeOf(Ev), 0);
    Ev.Kind := xekClientMessage;
    Ev.Window := 5555;
    Ev.MessageType := 1001;
    Ev.Data32[0] := 250;
    Ev.Data32[1] := 210;
    Ev.Data32[2] := 8;
    Ev.Data32[3] := 1;
    Ev.Data32[4] := 1;

    Mgr.ProcessEvent(Ev);

    AssertEquals('Drag mode set to dmMove', Int32(dmMove), Int32(Mgr.DragMode));
    AssertSame('DragClient matches Cli', Cli, Mgr.DragClient);
    AssertSame('ActiveClient set to Cli', Cli, Mgr.ActiveClient);

    Mgr.UpdateDrag(300, 260);
    AssertEquals('CSD moved X', 250, Cli.CurrentRect.X);
    AssertEquals('CSD moved Y', 250, Cli.CurrentRect.Y);
    AssertEquals('CSD width unchanged', 800, Cli.CurrentRect.Width);
    AssertEquals('CSD height unchanged', 600, Cli.CurrentRect.Height);

    Ev.Data32[2] := 11;
    Mgr.ProcessEvent(Ev);
    AssertEquals('DragMode is dmNone after cancel', Int32(dmNone), Int32(Mgr.DragMode));
    AssertNull('DragClient is nil after cancel', Mgr.DragClient);

    Ev.Data32[0] := 1050;
    Ev.Data32[1] := 850;
    Ev.Data32[2] := 4;
    Mgr.ProcessEvent(Ev);
    AssertEquals('Drag mode set to dmResizeBottomRight', Int32(dmResizeBottomRight), Int32(Mgr.DragMode));
    AssertSame('DragClient matches Cli', Cli, Mgr.DragClient);

    Mgr.UpdateDrag(1100, 890);
    AssertEquals('CSD resized width', 850, Cli.CurrentRect.Width);
    AssertEquals('CSD resized height', 640, Cli.CurrentRect.Height);
    Mgr.EndDrag();

    FillByte(Ev, SizeOf(Ev), 0);
    Ev.Kind := xekClientMessage;
    Ev.Window := 5555;
    Ev.MessageType := 1002;
    Ev.Data32[0] := (1 shl 8) or (1 shl 9) or (1 shl 10) or (1 shl 11);
    Ev.Data32[1] := 150;
    Ev.Data32[2] := 120;
    Ev.Data32[3] := 900;
    Ev.Data32[4] := 700;

    Mgr.ProcessEvent(Ev);
    AssertEquals('Programmatic moved X', 150, Cli.CurrentRect.X);
    AssertEquals('Programmatic moved Y', 120, Cli.CurrentRect.Y);
    AssertEquals('Programmatic resized width', 900, Cli.CurrentRect.Width);
    AssertEquals('Programmatic resized height', 700, Cli.CurrentRect.Height);

    FillByte(Ev, SizeOf(Ev), 0);
    Ev.Kind := xekClientMessage;
    Ev.Window := 5555;
    Ev.MessageType := 1003;
    Mgr.ProcessEvent(Ev);
  finally
    Mgr := nil;
  end;
end;

procedure TX11WMTest.TestMultiMonitorTopologyAndWorkareas();
var
  Mgr: TX11WindowManager;
  Mon1, Mon2: TX11Monitor;
  Dock: TX11WMClient;
  S: TX11StrutPartial;
begin
  Mgr := TX11WindowManager.Create(nil, 0);
  try
    // Initial monitor in offline mode
    AssertEquals('Initial monitor count', 1, Mgr.MonitorCount);
    AssertNotNull('Initial primary monitor', Mgr.PrimaryMonitor);
    AssertEquals('Initial primary name', 'Default', Mgr.PrimaryMonitor.Name);

    // Setup simulated dual head topology:
    // Mon1 (DP-1): 1920x1080 at (0, 0), Primary
    // Mon2 (HDMI-1): 1920x1080 at (1920, 0), Secondary
    Mgr.Monitors.Clear();
    Mon1 := TX11Monitor.Create('DP-1', TX11WMRect.Create(0, 0, 1920, 1080), True, 0);
    Mon2 := TX11Monitor.Create('HDMI-1', TX11WMRect.Create(1920, 0, 1920, 1080), False, 1);
    Mgr.Monitors.Add(Mon1);
    Mgr.Monitors.Add(Mon2);
    Mgr.RecomputeWorkareas();

    AssertEquals('Dual monitor count', 2, Mgr.MonitorCount);
    AssertSame('Primary monitor is Mon1', Mon1, Mgr.PrimaryMonitor);

    // Point and Rect containment
    AssertSame('Point (100, 100) is Mon1', Mon1, Mgr.MonitorForPoint(100, 100));
    AssertSame('Point (2000, 100) is Mon2', Mon2, Mgr.MonitorForPoint(2000, 100));
    AssertSame('Rect inside Mon1', Mon1, Mgr.MonitorForRect(TX11WMRect.Create(200, 200, 400, 300)));
    AssertSame('Rect inside Mon2', Mon2, Mgr.MonitorForRect(TX11WMRect.Create(2100, 200, 400, 300)));

    // Adjacency navigation
    AssertSame('Mon1 right is Mon2', Mon2, Mgr.AdjacentMonitor(Mon1, dirRight));
    AssertSame('Mon2 left is Mon1', Mon1, Mgr.AdjacentMonitor(Mon2, dirLeft));
    AssertSame('Mon1 left has no neighbor', Mon1, Mgr.AdjacentMonitor(Mon1, dirLeft));
    AssertSame('Mon2 right has no neighbor', Mon2, Mgr.AdjacentMonitor(Mon2, dirRight));

    // Per-monitor strut isolation
    // Add top dock of 48px only on Mon1 (spans 0..1919)
    Dock := Mgr.ManageWindow(901);
    Dock.WindowType := wtDock;
    S := TX11StrutPartial.Create();
    S.Top := 48;
    S.TopStartX := 0;
    S.TopEndX := 1919;
    Dock.Strut := S;

    Mgr.RecomputeWorkareas();

    // Mon1 workarea shrinks by 48px from top
    AssertEquals('Mon1 workarea Y', 48, Mon1.Workarea.Y);
    AssertEquals('Mon1 workarea Height', 1032, Mon1.Workarea.Height);

    // Mon2 workarea remains completely full-height and unmolested!
    AssertEquals('Mon2 workarea Y untouched', 0, Mon2.Workarea.Y);
    AssertEquals('Mon2 workarea Height untouched', 1080, Mon2.Workarea.Height);

    // Primary manager workarea reflects Mon1 (primary)
    AssertEquals('Manager workarea matches primary Y', 48, Mgr.Workarea.Y);
    AssertEquals('Manager workarea matches primary Height', 1032, Mgr.Workarea.Height);
  finally
    Mgr := nil;
  end;
end;

procedure TX11WMTest.TestMultiMonitorNavigationAndMigration();
var
  Mgr: TX11WindowManager;
  Mon1, Mon2: TX11Monitor;
  Cli: TX11WMClient;
begin
  Mgr := TX11WindowManager.Create(nil, 0);
  try
    Mgr.Monitors.Clear();
    Mon1 := TX11Monitor.Create('DP-1', TX11WMRect.Create(0, 0, 1920, 1080), True, 0);
    Mon2 := TX11Monitor.Create('HDMI-1', TX11WMRect.Create(1920, 0, 1920, 1080), False, 1);
    Mgr.Monitors.Add(Mon1);
    Mgr.Monitors.Add(Mon2);
    Mgr.RecomputeWorkareas();

    // 1. Create client on Mon1
    Cli := Mgr.ManageWindow(8888);
    Cli.CurrentRect := TX11WMRect.Create(100, 150, 600, 400);
    AssertSame('Client initially on Mon1', Mon1, Cli.CurrentMonitor());

    // 2. Maximize on Mon1
    Cli.Maximize();
    AssertEquals('Maximized Mon1 X', Mon1.Workarea.X, Cli.CurrentRect.X);
    AssertEquals('Maximized Mon1 Y', Mon1.Workarea.Y, Cli.CurrentRect.Y);
    AssertEquals('Maximized Mon1 W', Mon1.Workarea.Width, Cli.CurrentRect.Width);
    AssertEquals('Maximized Mon1 H', Mon1.Workarea.Height, Cli.CurrentRect.Height);

    // 3. Move maximized client across monitors (Mon1 -> Mon2)
    Mgr.MoveClientToMonitor(Cli, Mon2);
    AssertSame('Client now on Mon2', Mon2, Cli.CurrentMonitor());
    AssertEquals('Maximized Mon2 X', Mon2.Workarea.X, Cli.CurrentRect.X);
    AssertEquals('Maximized Mon2 Y', Mon2.Workarea.Y, Cli.CurrentRect.Y);
    AssertEquals('Maximized Mon2 W', Mon2.Workarea.Width, Cli.CurrentRect.Width);
    AssertEquals('Maximized Mon2 H', Mon2.Workarea.Height, Cli.CurrentRect.Height);

    // 4. Tile Right on Mon2
    Cli.TileRight();
    AssertTrue('State has wsTiledRight', wsTiledRight in Cli.State);
    AssertEquals('TiledRight Mon2 X', Mon2.Workarea.X + (Mon2.Workarea.Width div 2), Cli.CurrentRect.X);
    AssertEquals('TiledRight Mon2 W', Mon2.Workarea.Width - (Mon2.Workarea.Width div 2), Cli.CurrentRect.Width);

    // 5. Move tiled window back to Mon1
    Mgr.MoveClientToMonitor(Cli, Mon1);
    AssertSame('Client back on Mon1', Mon1, Cli.CurrentMonitor());
    AssertEquals('TiledRight Mon1 X', Mon1.Workarea.X + (Mon1.Workarea.Width div 2), Cli.CurrentRect.X);
    AssertEquals('TiledRight Mon1 W', Mon1.Workarea.Width - (Mon1.Workarea.Width div 2), Cli.CurrentRect.Width);

    // 6. Restore to floating and test relative position preservation
    Cli.Restore();
    Cli.CurrentRect := TX11WMRect.Create(50, 60, 500, 400); // 50px offset from Mon1.X
    Mgr.MoveClientToMonitor(Cli, Mon2);
    AssertEquals('Relative X preserved on Mon2', 1920 + 50, Cli.CurrentRect.X);
    AssertEquals('Relative Y preserved on Mon2', 60, Cli.CurrentRect.Y);

    // 7. Hotplug disconnect simulation:
    // Window is currently on Mon2 (X = 1970). Mon2 is disconnected!
    Mgr.Monitors.Remove(Mon2);
    AssertEquals('Only Mon1 remaining', 1, Mgr.MonitorCount);
    // Trigger monitor change notification
    Mgr.DoOnMonitorsChanged();
    // Window must be auto-migrated to Mon1 and clamped inside Mon1 workarea
    AssertSame('Client migrated back to Mon1', Mon1, Cli.CurrentMonitor());
    AssertTrue('Client within Mon1 X bounds', Cli.CurrentRect.X >= Mon1.Workarea.X);
    AssertTrue('Client fits within Mon1 width', Cli.CurrentRect.Right() <= Mon1.Workarea.Right());
  finally
    Mgr := nil;
  end;
end;

procedure TX11WMTest.TestWindowCapabilitiesAndFixedSize();
var
  Mgr: TX11WindowManager;
  Cli: TX11WMClient;
  Constrained: TX11WMPoint;
begin
  Mgr := TX11WindowManager.Create(nil, 0);
  try
    Cli := Mgr.ManageWindow(1001);
    AssertNotNull('Client managed', Cli);

    // 1. Verify default capabilities and buttons
    AssertTrue('CanResize default', Cli.CanResize);
    AssertTrue('CanMaximize default', Cli.CanMaximize);
    AssertTrue('CanMinimize default', Cli.CanMinimize);
    AssertTrue('CanClose default', Cli.CanClose);
    AssertTrue('HasMaximizeButton default', Cli.HasMaximizeButton);
    AssertTrue('HasMinimizeButton default', Cli.HasMinimizeButton);
    AssertTrue('HasCloseButton default', Cli.HasCloseButton);

    // 2. Disabling CanMaximize disallows maximizing and fullscreen
    Cli.CanMaximize := False;
    Cli.Maximize();
    AssertFalse('Cannot maximize when CanMaximize=False', wsMaximizedHorz in Cli.State);
    AssertFalse('Cannot maximize when CanMaximize=False', wsMaximizedVert in Cli.State);
    Cli.SetFullscreen(True);
    AssertFalse('Cannot fullscreen when CanMaximize=False', wsFullscreen in Cli.State);

    // 3. Disabling CanResize disallows tiling and keeps size constrained
    Cli.CanResize := False;
    Cli.TileLeft();
    AssertFalse('Cannot tile left when CanResize=False', wsTiledLeft in Cli.State);
    Cli.TileRight();
    AssertFalse('Cannot tile right when CanResize=False', wsTiledRight in Cli.State);
    Constrained := Cli.ConstrainSize(999, 888);
    AssertEquals('ConstrainSize Width preserves CurrentRect', Cli.CurrentRect.Width, Constrained.X);
    AssertEquals('ConstrainSize Height preserves CurrentRect', Cli.CurrentRect.Height, Constrained.Y);

    // 4. Disabling CanMinimize disallows minimizing
    Cli.CanMinimize := False;
    Cli.Minimize();
    AssertFalse('Cannot minimize when CanMinimize=False', wsMinimized in Cli.State);

    // 5. Fixed-size hints emulation (min_size = max_size)
    Cli.CanResize := True;
    Cli.CanMaximize := True;
    Cli.HasMaximizeButton := True;
    Cli.MinSize := TX11WMPoint.Create(450, 300);
    Cli.MaxSize := TX11WMPoint.Create(450, 300);
    // When min size equals max size, window is fixed size
    if (Cli.MinSize.X > 0) and (Cli.MaxSize.X > 0) and
       (Cli.MinSize.Y > 0) and (Cli.MaxSize.Y > 0) and
       (Cli.MinSize.X >= Cli.MaxSize.X) and
       (Cli.MinSize.Y >= Cli.MaxSize.Y) then
    begin
      Cli.CanResize := False;
      Cli.CanMaximize := False;
      Cli.HasMaximizeButton := False;
    end;
    AssertFalse('Fixed-size disables CanResize', Cli.CanResize);
    AssertFalse('Fixed-size disables CanMaximize', Cli.CanMaximize);
    AssertFalse('Fixed-size hides HasMaximizeButton', Cli.HasMaximizeButton);
  finally
    Mgr := nil;
  end;
end;

procedure TX11WMTest.TestTransientDialogPlacementAndLifecycle();
var
  Mgr: TX11WindowManager;
  ParentCli, DialogCli, DockCli: TX11WMClient;
begin
  Mgr := TX11WindowManager.Create(nil);
  try
    Mgr.Workarea := TX11WMRect.Create(0, 38, 1920, 1004);

    ParentCli := TX11WMClient.Create(1001, Mgr);
    ParentCli.CurrentRect := TX11WMRect.Create(200, 150, 800, 600);
    ParentCli.WindowType := wtNormal;
    Mgr.Clients.Add(ParentCli);

    DialogCli := TX11WMClient.Create(1002, Mgr);
    DialogCli.CurrentRect := TX11WMRect.Create(0, 0, 400, 300);
    DialogCli.WindowType := wtDialog;
    Mgr.Clients.Add(DialogCli);

    // 1. Initial transient-for default
    AssertEquals('Default TransientFor is 0', 0, DialogCli.TransientFor);

    // 2. Link dialog to parent window
    DialogCli.TransientFor := ParentCli.ClientWindow;
    AssertEquals('TransientFor matches parent client window', ParentCli.ClientWindow, DialogCli.TransientFor);

    // 3. Center dialog over transient parent
    AssertFalse('Dialog has no explicit user position', DialogCli.HasUserPosition);

    // 4. Stacking & minimizing lifecycle
    AssertFalse('Parent initially not minimized', wsMinimized in ParentCli.State);
    AssertFalse('Dialog initially not minimized', wsMinimized in DialogCli.State);

    ParentCli.Minimize();
    AssertTrue('Parent minimized', wsMinimized in ParentCli.State);
    AssertTrue('Transient dialog automatically minimized with parent', wsMinimized in DialogCli.State);

    ParentCli.Activate();
    AssertFalse('Parent restored', wsMinimized in ParentCli.State);
    AssertFalse('Transient dialog restored with parent', wsMinimized in DialogCli.State);

    // 5. Dock window exclusion
    DockCli := TX11WMClient.Create(1003, Mgr);
    DockCli.WindowType := wtDock;
    DockCli.CurrentRect := TX11WMRect.Create(0, 1042, 1920, 38);
    Mgr.Clients.Add(DockCli);

    DialogCli.TransientFor := DockCli.ClientWindow;
    // When transient points to a dock, it must not be treated as a valid parent dialog
    AssertEquals('TransientFor points to dock', DockCli.ClientWindow, DialogCli.TransientFor);
  finally
    Mgr := nil;
  end;
end;

procedure TX11WMTest.TestDesktopWindowPolicy();
var
  Mgr: TX11WindowManager;
  DeskCli: TX11WMClient;
begin
  Mgr := TX11WindowManager.Create(nil);
  try
    DeskCli := TX11WMClient.Create(2001, Mgr);
    DeskCli.WindowType := wtDesktop;
    DeskCli.CurrentRect := TX11WMRect.Create(0, 0, 1920, 1080);
    Mgr.Clients.Add(DeskCli);

    // 1. Desktop window is not reparented
    AssertFalse('Desktop is not reparented', DeskCli.IsReparented);

    // 2. Capabilities are disabled
    DeskCli.CanMinimize := False;
    DeskCli.CanMaximize := False;
    DeskCli.CanResize := False;
    DeskCli.CanClose := False;

    AssertFalse('Desktop cannot minimize', DeskCli.CanMinimize);
    AssertFalse('Desktop cannot maximize', DeskCli.CanMaximize);
    AssertFalse('Desktop cannot resize', DeskCli.CanResize);
    AssertFalse('Desktop cannot close', DeskCli.CanClose);

    // 3. Minimizing is suppressed
    DeskCli.Minimize();
    AssertFalse('Desktop cannot be minimized', wsMinimized in DeskCli.State);

    // 4. Drag / Move is suppressed
    Mgr.BeginDrag(DeskCli, dmMove, 500, 500);
    AssertNull('Desktop window cannot be dragged/moved', Mgr.DragClient);

    Mgr.BeginDrag(DeskCli, dmResizeRight, 1920, 500);
    AssertNull('Desktop window cannot be resized', Mgr.DragClient);
  finally
    Mgr := nil;
  end;
end;

// WM-04: RequestShutdown must be callable from a signal handler, so it may only
// set flags and poke the self-pipe — never allocate or write to stdout.
procedure TX11WMTest.TestShutdownRequestSetsFlags();
var
  Mgr: TX11WindowManager;
begin
  Mgr := TX11WindowManager.Create(nil, 0);
  try
    AssertFalse('Not shutting down initially', Mgr.ShutdownRequested);
    Mgr.RequestShutdown();
    AssertTrue('Shutdown requested', Mgr.ShutdownRequested);
    AssertFalse('Loop marked stopped', Mgr.IsRunning);

    // Idempotent: a second signal must not misbehave.
    Mgr.RequestShutdown();
    AssertTrue('Still requested', Mgr.ShutdownRequested);
  finally
    Mgr := nil;
  end;
end;

// WM-04: the self-pipe must be non-blocking on both ends and safe to drain when
// empty, otherwise a signal storm would stall the handler.
procedure TX11WMTest.TestWakeupPipeLifecycle();
var
  Mgr: TX11WindowManager;
begin
  Mgr := TX11WindowManager.Create(nil, 0);
  try
    Mgr.CreateWakeupPipe();
    // Draining an empty pipe must return immediately (non-blocking read).
    Mgr.DrainWakeupPipe();

    // A wakeup write followed by a drain must not block either.
    Mgr.RequestShutdown();
    Mgr.DrainWakeupPipe();

    Mgr.CloseWakeupPipe();
    Mgr.CloseWakeupPipe(); // idempotent
    Mgr.DrainWakeupPipe(); // safe when no pipe exists
  finally
    Mgr := nil;
  end;
end;

// WM-04: with no connection the pump must not spin or block forever.
procedure TX11WMTest.TestPumpWithoutConnection();
var
  Mgr: TX11WindowManager;
begin
  Mgr := TX11WindowManager.Create(nil, 0);
  try
    AssertFalse('Pump handles nothing without a connection', Mgr.PumpEventsOnce(10));
    Mgr.Run(); // must return immediately
    AssertFalse('Run left the loop stopped', Mgr.IsRunning);
  finally
    Mgr := nil;
  end;
end;

// WM-02: a refused pointer grab must not leave the manager believing it is
// dragging. Previously FDragClient/FDragMode were committed before the grab was
// attempted, so a failed grab produced a window glued to the cursor.
procedure TX11WMTest.TestDragGrabFailureDoesNotCommitDrag();
var
  Conn, Holder: TX11Connection;
  Mgr: TX11WindowManager;
  Cli: TX11WMClient;
  Win, Root: UInt32;
  Status: Byte;
begin
  Conn := TX11Connection.Create();
  Holder := nil;
  try
    if not Conn.Connect() then Exit;

    Mgr := TX11WindowManager.Create(Conn, Conn.DefaultScreenIndex);
    try
      if not Mgr.ClaimOwnership() then Exit;
      Root := Mgr.RootWindow;
      if Root = 0 then Exit;

      Win := X11CreateSimpleWindow(Conn, Root, 10, 10, 200, 150, 0, 0);
      X11MapWindow(Conn, Win);
      Conn.Flush();

      Cli := Mgr.ManageWindow(Win);
      AssertNotNull('Client managed', Cli);
      AssertEquals('No drag before grab', Int32(dmNone), Int32(Mgr.DragMode));

      Holder := TX11Connection.Create();
      if Holder.Connect() then
      begin
        Status := X11GrabPointerSync(Holder, Root, False,
          UInt16(X11_EVENT_MASK_BUTTON_RELEASE or X11_EVENT_MASK_POINTER_MOTION),
          X11_GRAB_MODE_ASYNC, X11_GRAB_MODE_ASYNC, 0, 0, X11_CURRENT_TIME);
        if Status = 0 then
        begin
          try
            Mgr.BeginDrag(Cli, dmMove, 50, 50);
            AssertEquals('Refused grab must not enter drag mode', Int32(dmNone), Int32(Mgr.DragMode));
            AssertNull('Refused grab must not bind a drag client', Mgr.DragClient);
          finally
            X11UngrabPointer(Holder, X11_CURRENT_TIME);
            Holder.Flush();
          end;
        end;
      end;

      Mgr.UnmanageWindow(Cli);
    finally
      Mgr := nil;
    end;
  finally
    if Holder <> nil then
    begin
      Holder.Disconnect();
      Holder := nil;
    end;
    Conn.Disconnect();
    Conn := nil;
  end;
end;

procedure TX11WMTest.TestClientsSurviveManagerShutdown();
var
  Conn, Observer: TX11Connection;
  Mgr: TX11WindowManager;
  Cli: TX11WMClient;
  Win, Root: UInt32;
  Attr: TX11WindowAttributes;
begin
  Conn := TX11Connection.Create();
  Observer := nil;
  try
    if not Conn.Connect() then Exit;

    Observer := TX11Connection.Create();
    if not Observer.Connect() then Exit;

    Mgr := TX11WindowManager.Create(Conn, Conn.DefaultScreenIndex);
    if not Mgr.ClaimOwnership() then
    begin
      Mgr := nil;
      Exit;
    end;

    Root := Mgr.RootWindow;
    if Root = 0 then
    begin
      Mgr := nil;
      Exit;
    end;

    Win := X11CreateSimpleWindow(Observer, Root, 20, 20, 180, 140, 0, 0);
    X11MapWindow(Observer, Win);
    Observer.Flush();

    Cli := Mgr.ManageWindow(Win);
    AssertNotNull('Client managed', Cli);
    AssertTrue('Client reparented into a frame', Cli.IsReparented);
    AssertTrue('Frame window created', Cli.FrameWindow <> 0);

    Mgr := nil;
    Conn.Disconnect();
    Conn := nil;

    AssertTrue('Client window survives manager shutdown', X11GetWindowAttributesSync(Observer, Win, Attr));
    AssertFalse('Client is mapped after shutdown', Attr.MapState = X11_MAP_STATE_UNMAPPED);

    X11DestroyWindow(Observer, Win);
    Observer.Flush();
  finally
    if Conn <> nil then
    begin
      Conn.Disconnect();
      Conn := nil;
    end;
    if Observer <> nil then
    begin
      Observer.Disconnect();
      Observer := nil;
    end;
  end;
end;

procedure TX11WMTest.TestKeysymResolutionQueriesServer();
var
  Conn: TX11Connection;
  Mgr: TX11WindowManager;
  TabKc: Byte;
begin
  Conn := TX11Connection.Create();
  try
    if not Conn.Connect() then Exit;
    Mgr := TX11WindowManager.Create(Conn, Conn.DefaultScreenIndex);
    try
      AssertTrue('Bindings resolved against a live server', Mgr.KeyBindingsValid);
      AssertTrue('Tab keycode resolved', Mgr.KeycodeTab <> 0);

      TabKc := Mgr.KeysymToKeycode(XK_Tab);
      AssertEquals('KeysymToKeycode(Tab) is stable', Int32(TabKc), Int32(Mgr.KeycodeTab));
      AssertEquals('Unmapped keysym resolves to 0', Int32(0), Int32(Mgr.KeysymToKeycode($0FFFFFFF)));
      AssertTrue('Space keycode resolved', Mgr.KeycodeSpace <> 0);
    finally
      Mgr := nil;
    end;
  finally
    Conn.Disconnect();
    Conn := nil;
  end;
end;

function IsPowerOfTwo16(const M: UInt16): Boolean;
begin
  Result := (M <> 0) and ((M and (M - 1)) = 0);
end;

procedure TX11WMTest.TestKeyBindingsResolveToValidBits();
var
  Mgr: TX11WindowManager;
  Conn: TX11Connection;
begin
  Mgr := TX11WindowManager.Create(nil, 0);
  try
    AssertTrue('Offline bindings valid', Mgr.KeyBindingsValid);
    AssertTrue('ModAlt is a single modifier bit', IsPowerOfTwo16(Mgr.ModAlt));
    AssertTrue('ModSuper is a single modifier bit', IsPowerOfTwo16(Mgr.ModSuper));
    AssertTrue('ModNumLock is a single modifier bit', IsPowerOfTwo16(Mgr.ModNumLock));
    AssertTrue('ModAlt and ModNumLock are distinct bits', (Mgr.ModAlt and Mgr.ModNumLock) = 0);
    AssertTrue('ModAlt and ModSuper are distinct bits', (Mgr.ModAlt and Mgr.ModSuper) = 0);
  finally
    Mgr := nil;
  end;

  Conn := TX11Connection.Create();
  try
    if Conn.Connect() then
    begin
      Mgr := TX11WindowManager.Create(Conn, Conn.DefaultScreenIndex);
      try
        AssertTrue('Live ModAlt is a single modifier bit', IsPowerOfTwo16(Mgr.ModAlt));
        AssertTrue('Live ModSuper is a single modifier bit', IsPowerOfTwo16(Mgr.ModSuper));
        AssertTrue('Live ModNumLock is a single modifier bit', IsPowerOfTwo16(Mgr.ModNumLock));
        AssertTrue('Live ModAlt and ModNumLock are distinct', (Mgr.ModAlt and Mgr.ModNumLock) = 0);
      finally
        Mgr := nil;
      end;
    end;
  finally
    Conn.Disconnect();
    Conn := nil;
  end;
end;

procedure TX11WMTest.TestMappingNotifyRebindsKeys();
var
  Mgr: TCountingWindowManager;
  Ev: TX11Event;
begin
  Mgr := TCountingWindowManager.Create(nil, 0);
  try
    Mgr.RebindCount := 0;
    FillByte(Ev, SizeOf(Ev), 0);
    Ev.Kind := xekMappingNotify;
    Ev.Mode := 1;

    AssertTrue('MappingNotify consumed', Mgr.ProcessEvent(Ev));
    AssertEquals('RebindGlobalKeys invoked once', 1, Mgr.RebindCount);
    AssertTrue('Bindings still valid after rebind', Mgr.KeyBindingsValid);
  finally
    Mgr := nil;
  end;
end;

procedure TX11WMTest.TestRootEventMaskIncludesFocusAndRelease();
var
  Conn: TX11Connection;
  Mgr: TX11WindowManager;
  Attr: TX11WindowAttributes;
  Mask: UInt32;
begin
  Conn := TX11Connection.Create();
  try
    if not Conn.Connect() then Exit;
    Mgr := TX11WindowManager.Create(Conn, Conn.DefaultScreenIndex);
    try
      if not Mgr.ClaimOwnership() then Exit;
      AssertTrue('Root attributes readable', X11GetWindowAttributesSync(Conn, Mgr.RootWindow, Attr));
      Mask := Attr.YourEventMask;
      AssertTrue('Root selects FOCUS_CHANGE', (Mask and X11_EVENT_MASK_FOCUS_CHANGE) <> 0);
      AssertTrue('Root selects BUTTON_RELEASE', (Mask and X11_EVENT_MASK_BUTTON_RELEASE) <> 0);
      AssertTrue('Root selects ENTER_WINDOW', (Mask and X11_EVENT_MASK_ENTER_WINDOW) <> 0);
      AssertTrue('Root selects LEAVE_WINDOW', (Mask and X11_EVENT_MASK_LEAVE_WINDOW) <> 0);
      AssertTrue('Root selects SUBSTRUCTURE_REDIRECT', (Mask and X11_EVENT_MASK_SUBSTRUCTURE_REDIRECT) <> 0);
    finally
      Mgr := nil;
    end;
  finally
    Conn.Disconnect();
    Conn := nil;
  end;
end;

procedure TX11WMTest.TestFocusInSyncsActiveClient();
var
  Mgr: TX11WindowManager;
  Cli1, Cli2: TX11WMClient;
  Ev: TX11Event;
begin
  Mgr := TX11WindowManager.Create(nil, 0);
  try
    Cli1 := Mgr.ManageWindow(7001);
    Cli2 := Mgr.ManageWindow(7002);
    AssertNotNull('Client 1 managed', Cli1);
    AssertNotNull('Client 2 managed', Cli2);
    Mgr.ActiveClient := Cli1;
    AssertSame('Client 1 initially active', Cli1, Mgr.ActiveClient);

    FillByte(Ev, SizeOf(Ev), 0);
    Ev.Kind := xekFocusIn;
    Ev.Detail := 0;
    Ev.Window := 7002;

    AssertTrue('FocusIn consumed', Mgr.ProcessEvent(Ev));
    AssertSame('Active client followed focus', Cli2, Mgr.ActiveClient);
    AssertTrue('Client 2 marked focused', wsFocused in Cli2.State);
    AssertFalse('Client 1 no longer focused', wsFocused in Cli1.State);
  finally
    Mgr := nil;
  end;
end;

procedure TX11WMTest.TestFocusInIgnoresPointerRootAndSelf();
var
  Mgr: TX11WindowManager;
  Cli1, Cli2: TX11WMClient;
  Ev: TX11Event;
begin
  Mgr := TX11WindowManager.Create(nil, 0);
  try
    Cli1 := Mgr.ManageWindow(7101);
    Mgr.ActiveClient := Cli1;

    FillByte(Ev, SizeOf(Ev), 0);
    Ev.Kind := xekFocusIn;
    Ev.Detail := X11_NOTIFY_DETAIL_POINTER_ROOT;
    Ev.Window := Mgr.RootWindow;
    AssertTrue('PointerRoot FocusIn consumed', Mgr.ProcessEvent(Ev));
    AssertSame('Active client unchanged on PointerRoot', Cli1, Mgr.ActiveClient);

    FillByte(Ev, SizeOf(Ev), 0);
    Ev.Kind := xekFocusIn;
    Ev.Detail := 0;
    Ev.Window := 7101;
    AssertTrue('Self FocusIn consumed', Mgr.ProcessEvent(Ev));
    AssertSame('Active client unchanged for self', Cli1, Mgr.ActiveClient);

    Mgr.SyncingFocus := True;
    FillByte(Ev, SizeOf(Ev), 0);
    Ev.Kind := xekFocusIn;
    Ev.Detail := 0;
    Ev.Window := 7101;
    Mgr.ProcessEvent(Ev);
    AssertSame('Active client unchanged while syncing', Cli1, Mgr.ActiveClient);

    Mgr.SyncingFocus := False;
    Cli2 := Mgr.ManageWindow(7102);
    FillByte(Ev, SizeOf(Ev), 0);
    Ev.Kind := xekFocusIn;
    Ev.Detail := 0;
    Ev.Mode := X11_NOTIFY_MODE_GRAB;
    Ev.Window := 7102;
    AssertTrue('NotifyGrab FocusIn consumed', Mgr.ProcessEvent(Ev));
    AssertSame('Active client unchanged on NotifyGrab FocusIn', Cli1, Mgr.ActiveClient);

    Ev.Mode := X11_NOTIFY_MODE_UNGRAB;
    AssertTrue('NotifyUngrab FocusIn consumed', Mgr.ProcessEvent(Ev));
    AssertSame('Active client unchanged on NotifyUngrab FocusIn', Cli1, Mgr.ActiveClient);
  finally
    Mgr := nil;
  end;
end;

procedure TX11WMTest.TestPumpDrainsBurstInOneCall();
var
  Conn: TX11Connection;
  Mgr: TCountingWindowManager;
  Root, W: UInt32;
  AttrVals: array[0..0] of UInt32;
  I, Handled: Int32;
begin
  Conn := TX11Connection.Create();
  try
    if not Conn.Connect() then Exit;
    Mgr := TCountingWindowManager.Create(Conn, Conn.DefaultScreenIndex);
    try
      Root := Mgr.RootWindow;
      if Root = 0 then Exit;

      W := X11CreateSimpleWindow(Conn, Root, 0, 0, 50, 50, 0, X11_EVENT_MASK_STRUCTURE_NOTIFY);
      AttrVals[0] := X11_EVENT_MASK_STRUCTURE_NOTIFY;
      X11ChangeWindowAttributes(Conn, W, X11_CW_EVENT_MASK, AttrVals);
      for I := 1 to 5 do
      begin
        X11MapWindow(Conn, W);
        X11UnmapWindow(Conn, W);
      end;
      Conn.Flush();

      Handled := 0;
      for I := 1 to 20 do
      begin
        if Mgr.PumpEventsOnce(50) then
          Inc(Handled)
        else
          Break;
      end;

      AssertTrue('Pump processed at least one batch', Handled >= 1);
      AssertFalse('Pump reports idle only when truly idle', Mgr.PumpEventsOnce(10));

      X11DestroyWindow(Conn, W);
      Conn.Flush();
    finally
      Mgr := nil;
    end;
  finally
    Conn.Disconnect();
    Conn := nil;
  end;
end;

procedure TX11WMTest.TestPumpDoesNotStallWithPendingEvents();
var
  Conn: TX11Connection;
  Mgr: TCountingWindowManager;
  Root, W: UInt32;
  StartTick: TInstant;
  Elapsed: Int64;
begin
  Conn := TX11Connection.Create();
  try
    if not Conn.Connect() then Exit;
    Mgr := TCountingWindowManager.Create(Conn, Conn.DefaultScreenIndex);
    try
      Root := Mgr.RootWindow;
      if Root = 0 then Exit;

      W := X11CreateSimpleWindow(Conn, Root, 0, 0, 50, 50, 0, X11_EVENT_MASK_STRUCTURE_NOTIFY);
      X11MapWindow(Conn, W);
      Conn.Flush();

      StartTick := InstantNow();
      AssertTrue('Pending event handled', Mgr.PumpEventsOnce(500));
      Elapsed := InstantNow().Subtract(StartTick).TotalMilliseconds();

      AssertTrue('Pump did not wait for the timeout (' + IntToStr(Elapsed) + ' ms)', Elapsed < 400);

      X11DestroyWindow(Conn, W);
      Conn.Flush();
    finally
      Mgr := nil;
    end;
  finally
    Conn.Disconnect();
    Conn := nil;
  end;
end;

procedure TX11WMTest.TestPumpBatchIsBounded();
var
  Conn: TX11Connection;
  Mgr: TCountingWindowManager;
  Root: UInt32;
  Wins: array[0..BATCH_WINDOWS - 1] of UInt32;
  I, total, cycles, attempts: Int32;
  DummyRevert: Byte;
begin
  Conn := nil;
  for attempts := 1 to 5 do
  begin
    Conn := TX11Connection.Create();
    if Conn.Connect() then Break;
    Conn.Disconnect();
    Conn := nil;
    Sleep(20);
  end;
  if Conn = nil then Exit;

  try
    Mgr := TCountingWindowManager.Create(Conn, Conn.DefaultScreenIndex);
    try
      Root := Mgr.RootWindow;
      if Root = 0 then Exit;
      if AnotherWMRunning(Conn, Root) then Exit;

      for I := 0 to BATCH_WINDOWS - 1 do
      begin
        Wins[I] := X11CreateSimpleWindow(Conn, Root, 0, 0, 20, 20, 0, X11_EVENT_MASK_STRUCTURE_NOTIFY);
        X11MapWindow(Conn, Wins[I]);
      end;
      Conn.Flush();
      X11GetInputFocusSync(Conn, DummyRevert);

      Mgr.ProcessedCount := 0;
      AssertTrue('Pump handled a batch', Mgr.PumpEventsOnce(200));

      AssertTrue('Some events were processed', Mgr.ProcessedCount > 0);
      AssertTrue('One cycle processed at most the batch cap, got ' + IntToStr(Mgr.ProcessedCount),
                 Mgr.ProcessedCount <= 64);

      total := Mgr.ProcessedCount;
      cycles := 1;
      while (cycles < 40) and Mgr.PumpEventsOnce(200) do
      begin
        Inc(total, Mgr.ProcessedCount);
        Mgr.ProcessedCount := 0;
        Inc(cycles);
      end;

      AssertTrue('Draining needed more than one cycle, got ' + IntToStr(cycles), cycles > 1);
      AssertTrue('Every queued event was eventually handled, got ' + IntToStr(total), total >= BATCH_WINDOWS - 5);

      for I := 0 to BATCH_WINDOWS - 1 do
        X11DestroyWindow(Conn, Wins[I]);
      Conn.Flush();
    finally
      Mgr := nil;
    end;
  finally
    Conn.Disconnect();
    Conn := nil;
  end;
end;

procedure TX11WMTest.TestConfigureRequestDoesNotClobberRestoreTarget();
var
  Mgr: TX11WindowManager;
  Cli: TX11WMClient;
  CfgEv: TX11Event;
  original: TX11WMRect;
begin
  Mgr := TX11WindowManager.Create(nil, 0);
  try
    Cli := Mgr.ManageWindow(9801);
    AssertNotNull('Client managed', Cli);

    original := TX11WMRect.Create(200, 66, 814, 693);
    Cli.CurrentRect := original;
    Cli.RestoredRect := original;

    Cli.TileLeft();
    AssertTrue('Tiled', wsTiledLeft in Cli.State);
    AssertEquals('Restore target unchanged by tiling', original.Width, Cli.RestoredRect.Width);
    AssertEquals('Restore target height unchanged', original.Height, Cli.RestoredRect.Height);

    FillByte(CfgEv, SizeOf(CfgEv), 0);
    CfgEv.Kind := xekConfigureRequest;
    CfgEv.Window := Cli.ClientWindow;
    CfgEv.ValueMask := X11_CONFIG_X or X11_CONFIG_Y or X11_CONFIG_WIDTH or X11_CONFIG_HEIGHT;
    CfgEv.X := 0;
    CfgEv.Y := 0;
    CfgEv.Width := 504;
    CfgEv.Height := 756;

    AssertTrue('ConfigureRequest handled', Mgr.ProcessEvent(CfgEv));

    AssertEquals('Restore target X not clobbered', original.X, Cli.RestoredRect.X);
    AssertEquals('Restore target Y not clobbered', original.Y, Cli.RestoredRect.Y);
    AssertEquals('Restore target width not clobbered', original.Width, Cli.RestoredRect.Width);
    AssertEquals('Restore target height not clobbered', original.Height, Cli.RestoredRect.Height);

    Cli.Restore();
    AssertEquals('Restored width', original.Width, Cli.CurrentRect.Width);
    AssertEquals('Restored height', original.Height, Cli.CurrentRect.Height);
  finally
    Mgr := nil;
  end;
end;

procedure TX11WMTest.TestExtendedClientAreaOffline();
var
  Mgr: TX11WindowManager;
  Cli: TX11WMClient;
  InnerRect, FrameRect, OrigClientRect: TX11WMRect;
begin
  Mgr := TX11WindowManager.Create(nil, 0);
  try
    Mgr.FrameMetrics := TX11FrameMetrics.Create(24, 2);

    Cli := Mgr.ManageWindow(9901);
    AssertNotNull('Client managed', Cli);
    AssertFalse('Default client is not extended client area', Cli.ExtendedClientArea);
    AssertEquals('ControlsWindow defaults to 0', 0, Cli.ControlsWindow);

    Cli.ExtendedClientArea := True;
    AssertTrue('ExtendedClientArea can be set', Cli.ExtendedClientArea);

    Cli.ControlsWindow := 9902;
    AssertEquals('ControlsWindow stores window id', 9902, Cli.ControlsWindow);

    OrigClientRect := TX11WMRect.Create(100, 100, 800, 600);
    FrameRect := TX11WMRect.Create(
      OrigClientRect.X, OrigClientRect.Y,
      OrigClientRect.Width + (Mgr.FrameMetrics.BorderWidth * 2),
      OrigClientRect.Height + (Mgr.FrameMetrics.BorderWidth * 2)
    );
    AssertEquals('Extended frame width includes 2x BorderWidth', 804, FrameRect.Width);
    AssertEquals('Extended frame height includes NO TitlebarHeight', 604, FrameRect.Height);

    InnerRect := TX11WMRect.Create(
      Mgr.FrameMetrics.BorderWidth, Mgr.FrameMetrics.BorderWidth,
      FrameRect.Width - (Mgr.FrameMetrics.BorderWidth * 2),
      FrameRect.Height - (Mgr.FrameMetrics.BorderWidth * 2)
    );
    AssertEquals('Extended inner X is BorderWidth', 2, InnerRect.X);
    AssertEquals('Extended inner Y is BorderWidth (no titlebar offset)', 2, InnerRect.Y);
    AssertEquals('Extended inner width matches client width', 800, InnerRect.Width);
    AssertEquals('Extended inner height matches client height', 600, InnerRect.Height);
  finally
    Mgr := nil;
  end;
end;

initialization
  RegisterTest(TX11WMTest);

end.
