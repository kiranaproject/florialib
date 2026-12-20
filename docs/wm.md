# Floria.X11.WM — Window Manager Framework Specification

## 1. Overview and architecture

`Floria.X11.WM` (`floria-x11`) is a pure-Pascal X11 window management framework built directly over `Floria.X11.Wire`, `Floria.X11.Core`, `Floria.X11.EWMH`, and `Floria.X11.ICCCM`, with no `libxcb` or `libX11` dependencies.

The architecture separates window management from desktop shell clients:
1. **Window manager (`Floria.X11.WM`)**: Claims root `SubstructureRedirect`, reparents client windows into decorated frames, manages stacking and focus, coordinates virtual desktops, and publishes EWMH state.
2. **Compositor (`Floria.X11.WM.Compositor`)**: Uses `Floria.X11.Composite`, `Floria.X11.Damage`, `Floria.X11.XFixes`, and `Floria.X11.Render.Pictures` to maintain redirected offscreen pixmaps and composites damaged regions cleanly.

```
                         ┌─────────────────────────────────┐
                         │            X11 server           │
                         └───────────────┬─────────────────┘
                                         │ Wire socket (Floria.X11.Wire)
                                         ▼
                         ┌─────────────────────────────────┐
                         │  X11 core and extension units   │
                         │  (ICCCM, EWMH, RandR, Composite,│
                         │   Damage, Render, Shape, XFixes)│
                         └───────┬─────────────────┬───────┘
                                 │                 │
            ┌────────────────────┴───┐         ┌───┴────────────────────┐
            ▼                        ▼         ▼                        ▼
  ┌───────────────────┐    ┌─────────────────────────────────┐   ┌───────────────────────┐
  │   Floria.X11.WM   │    │    Floria.X11.WM.Compositor     │   │    floria-toolkit     │
  ├───────────────────┤    ├─────────────────────────────────┤   ├───────────────────────┤
  │ • SubstructureRedir│   │ • NameWindowPixmap redirection  │   │ • Frame painters      │
  │ • Frame reparent  │    │ • Incremental Damage tracking   │   │ • Custom titlebars    │
  │ • Stack and focus │    │ • Region subtraction            │   │ • Widget UI tree      │
  │ • Workspaces/EWMH │    │ • Overlay presentation          │   │                       │
  └───────────────────┘    └─────────────────────────────────┘   └───────────────────────┘
```

---

## 2. Core data types and records

### `TX11FrameMetrics`
Defines the spatial geometry and border insets for client window decoration frames:
```pascal
type
  TX11FrameInsets = record
    Left   : Int32;
    Top    : Int32;
    Right  : Int32;
    Bottom : Int32;
  end;

  TX11FrameMetrics = record
    TitlebarHeight : Int32; // Height of the top titlebar (e.g. 24px)
    BorderWidth    : Int32; // Width of surrounding window border (e.g. 1px)
    Insets         : TX11FrameInsets; // Total frame insets surrounding the client
  end;
```

### `TX11WindowState` and flags
Tracks window state transitions and EWMH properties:
```pascal
type
  TX11WindowStateFlag = (
    wsMinimized,
    wsMaximizedHorz,
    wsMaximizedVert,
    wsFullscreen,
    wsSticky,
    wsAbove,
    wsBelow,
    wsHidden,
    wsFocused
  );
  TX11WindowState = set of TX11WindowStateFlag;

  TX11WindowType = (
    wtNormal,
    wtDialog,
    wtDock,
    wtDesktop,
    wtToolbar,
    wtMenu,
    wtUtility,
    wtSplash
  );
```

---

## 3. Client representation (`TX11WMClient`)

`TX11WMClient` represents an actively managed top-level client application window and its surrounding decoration frame.

### Properties
- `ClientWindow`: `UInt32` — Raw client X11 resource ID.
- `FrameWindow`: `UInt32` — Reparented container frame window ID.
- `Title`: `string` — Synchronized from `_NET_WM_NAME` or `WM_NAME`.
- `WindowClass`: `string` — Instance and class names from `WM_CLASS`.
- `Pid`: `UInt32` — Process ID from `_NET_WM_PID`.
- `Desktop`: `Int32` — Virtual desktop index (or `$FFFFFFFF` for sticky).
- `WindowType`: `TX11WindowType` — Detected from `_NET_WM_WINDOW_TYPE`.
- `State`: `TX11WindowState` — Current state set.
- `CurrentRect`: `TX11WMRect` — Current frame geometry (`X`, `Y`, `Width`, `Height`).
- `RestoredRect`: `TX11WMRect` — Cached geometry used when unmaximizing or exiting fullscreen.
- `SupportsDeleteWindow`: `Boolean` — `True` when `WM_DELETE_WINDOW` protocol is present.
- `SupportsTakeFocus`: `Boolean` — `True` when `WM_TAKE_FOCUS` protocol is present.

### Operations and state transitions
- `procedure Activate();` — Raises the frame window, focuses input, and updates `_NET_ACTIVE_WINDOW`.
- `procedure Close();` — Gracefully requests termination via `WM_DELETE_WINDOW` client message (or `X11KillClient` fallback).
- `procedure Maximize();` / `procedure Restore();` — Toggles maximization, adjusts to available screen workarea, and preserves restored bounds.
- `procedure Minimize();` — Unmaps the frame and updates state to iconic.
- `procedure SetFullscreen(const AFullscreen: Boolean);` — Removes decoration insets and expands over the display monitor.
- `procedure Move(const AX, AY: Int32);` — Moves the frame container.
- `procedure Resize(const AWidth, AHeight: Int32);` — Resizes frame and child client window according to insets.
- `procedure SetDesktop(const ADesktopIndex: Int32);` — Moves client between virtual workspaces.

---

## 4. Window manager core (`TX11WindowManager`)

`TX11WindowManager` is the master controller managing root redirection, event routing, and EWMH synchronization.

### Lifecycle and initialization
1. **Connect**: Connects directly via `TX11Connection` or attaches to an existing connection.
2. **Claim ownership**: Sets `SubstructureRedirect` and `SubstructureNotify` on the root window using checked `ChangeWindowAttributes`. Detects `BadAccess` cleanly if another window manager is active.
3. **EWMH initialization**: Creates a supporting WM check window, registers `_NET_SUPPORTED` atoms, publishes `_NET_SUPPORTING_WM_CHECK`, and sets `_NET_WM_NAME`.
4. **Initial window scan**: Queries existing top-level windows via `X11QueryTreeSync` and adopts pre-existing windows.

### Window filtering and decoration policy
- **Override-redirect bypass**: Windows with `override_redirect = 1` (menus, tooltips, popups) are never reparented or managed.
- **Dock and desktop bypass**: Windows with `_NET_WM_WINDOW_TYPE_DOCK` or `_NET_WM_WINDOW_TYPE_DESKTOP` are mapped directly without frame reparenting or titlebars.
- **Normal and dialog windows**: Reparented into frame windows with configured `TX11FrameMetrics`.

### Virtual desktops and workspaces
- `DesktopCount: Int32` — Number of workspaces (`_NET_NUMBER_OF_DESKTOPS`).
- `CurrentDesktop: Int32` — Active workspace index (`_NET_CURRENT_DESKTOP`).
- `DesktopNames: TStringList` — Workspace names (`_NET_DESKTOP_NAMES`).
- **Switching logic**: Unmaps non-sticky clients of the previous desktop and maps clients belonging to the newly selected desktop.

### Interactive operations
- **Mouse drag tracking**: Titlebar drag-to-move and frame border drag-to-resize.
- **EWMH move/resize**: Responds to `_NET_WM_MOVERESIZE` client messages triggered by client-side decorated windows.

### Event processing and extensibility
- `function ProcessEvent(const ARawEvent: TBytes): Boolean;`
- `procedure Run();` — Main `poll()`-based event loop with clean shutdown support.
- **Virtual hooks and callbacks**:
  - `DoOnClientMapped(const AClient: TX11WMClient); virtual;`
  - `DoOnClientUnmapped(const AClient: TX11WMClient); virtual;`
  - `DoOnClientActivated(const AClient: TX11WMClient); virtual;`
  - `DoOnClientConfigure(const AClient: TX11WMClient); virtual;`
  - `DoOnDesktopChanged(const AOldDesktop, ANewDesktop: Int32); virtual;`
  - `property OnFramePaint: TX11FramePaintEvent read ... write ...;`

---

## 5. Testing and verification

### Test suites (`x11/src/test/pascal/floria.x11.wm*.test.pas`)
- **Offline unit tests**:
  - Frame metrics and geometry calculations.
  - State machine transitions (maximize, restore, fullscreen, minimize).
  - Virtual desktop filtering during workspace switches.
  - ICCCM size constraints and aspect ratio clamping.
- **Live X11 integration tests**:
  - EWMH atom initialization and check window creation (gated cleanly when running without `$DISPLAY`).
- **Workflow commands**:
  - Run `DISPLAY=:0 pasbuild test -m floria-x11 --compiler ~/.local/bin/blaise`.
  - Install with `pasbuild install -m floria-x11 --compiler ~/.local/bin/blaise`.
