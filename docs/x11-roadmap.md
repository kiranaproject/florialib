# Pure Object Pascal X11 Wire Protocol Roadmap

> [!NOTE]
> Status: Implemented across Phases 1–6. `floria-x11` (`x11/`) replaced
> `bindings/` and `xcb/`, `Floria.Toolkit.Backend.EGL` uses `DRI3` + `Present` +
> `GBM` DMA-BUF swapchains by default with `FT_EGL_FORCE_X11=1` Stage A
> fallback, and `tools/x11poc` has been retired.

This specification defines the engineering plan to replace `libxcb*` shared-library bindings (`bindings/`) and wrapper layers (`xcb/`) in `florialib` with a first-party asynchronous X11 wire implementation written in Object Pascal.

---

## Motivation and Problem Statement

`florialib` currently interacts with the X server through 12 generated C-binding units in `bindings/` linking 13 external shared libraries (`libxcb`, `libxcb-composite`, `libxcb-damage`, `libxcb-randr`, `libxcb-render`, `libxcb-shape`, `libxcb-shm`, `libxcb-xfixes`, `libxcb-cursor`, `libxcb-keysyms`, `libxcb-icccm`, `libxcb-ewmh`, `libxcb-xinerama`). Relying on C bindings introduces several operational constraints:

1. **Link-time unversioned `.so` symlink requirement**: Builds require unversioned `-dev` symlinks (`libxcb-icccm.so`, `libxcb-ewmh.so`, etc.) exposed via `LIBRARY_PATH` at compile time and `LD_LIBRARY_PATH` at test runtime when running compiled `TestRunner` binaries.
2. **Opaque C state and manual allocation ownership**: `xcb_connection_t`, reply structs (`xcb_*_reply_t`), generic events (`xcb_generic_event_t`), and key-symbol tables are C-heap allocations managed with explicit `libc` `free()` calls outside Blaise ARC.
3. **Generated wrapper gaps**: Extensions such as `xcb_render` omit requests whose headers are filtered during binding generation, requiring manual C prototypes inside `Floria.XCB.Render.Pictures`.
4. **Optional `libX11` runtime coupling**: `Floria.Toolkit.Backend.EGL` currently loads `libX11.so.6` (`XOpenDisplay`) dynamically at runtime to obtain an `EGLNativeDisplayType` for `eglGetDisplay`.

Because the X11 core and extension protocols are documented binary request/reply/event streams carried over a local `AF_UNIX` socket with `SCM_RIGHTS` file-descriptor passing, implementing the wire encoder, sequence multiplexer, and extension codecs directly in Pascal eliminates `libxcb*` link dependencies while retaining asynchronous request pipelining.

---

## Initial Wire Implementation (`x11/`)

The initial proof-of-concept units were promoted directly into [`x11/project.xml`](../x11/project.xml) and consolidated into `floria-x11`:

- [`floria.x11.auth.pas`](../x11/src/main/pascal/floria.x11.auth.pas): `$DISPLAY` parser (`ParseX11Display`) and `$XAUTHORITY` / `~/.Xauthority` binary `MIT-MAGIC-COOKIE-1` reader (`ReadX11AuthCookie`).
- [`floria.x11.wire.pas`](../x11/src/main/pascal/floria.x11.wire.pas): Asynchronous `TX11Connection` over `AF_UNIX` (abstract `/tmp/.X11-unix/X<n>` with filesystem fallback), little-endian setup handshake, `BIG-REQUESTS` negotiation, 64-bit sequence widening with automatic 32k-request `GetInputFocus` wraparound sync, write batching (`FWriteBuf`), cookie/reply multiplexer (`AwaitReply`, `CheckRequest`), non-blocking event FIFO (`GE_Generic` type 35 length handling), `SCM_RIGHTS` FD passing (`SendRequestWithFds`, `DrainSocketOnce`), and `memfd_create`/`ftruncate`/`mmap` helpers (`X11CreateShmFd`).
- [`floria.x11.core.pas`](../x11/src/main/pascal/floria.x11.core.pas): Batched atom interning (`X11InternAtomsBatch`), window/GC lifecycle, UTF-8 properties, `WM_PROTOCOLS`, synchronous `GetGeometry`, `PutImage` (with automatic `BIG-REQUESTS` / max-request-length row chunking), `MIT-SHM` 1.2 `AttachFd` / `ShmPutImage`, and typed event decoding.

Verified metrics on `DISPLAY=:0` (`XLibre` release `12502002`, `1920x1080` depth `24`):

- `ldd` dynamic dependencies: `linux-vdso.so.1`, `libc.so.6`, `libdl.so.2`, `/lib64/ld-linux-x86-64.so.2` (zero `libxcb*`, zero `libX11`).
- Self-test results: `BIG-REQUESTS` active (`MaxReqLen4=4194303`), `MIT-SHM v1.2` (`opcode=148`, `firstEvent=65`), 6 atoms interned in one flush, `320x200` mapped window geometry verified, `256000`-byte `PutImage` upload, `MIT-SHM AttachFd` + `ShmPutImage` completion event received, `GetInputFocus` reply synced (`sequence=20`), zero async X11 errors.

---

## Current XCB Dependency Surface

| Module / Unit | Current C Library / Binding Imports | Replacement Target |
|---|---|---|
| `bindings/` (`floria-bindings`) | `xcb`, `xcb_composite`, `xcb_damage`, `xcb_ewmh`, `xcb_icccm`, `xcb_randr`, `xcb_render`, `xcb_shape`, `xcb_shm`, `xcb_xfixes`, `xcb_cursor`, `xcb_keysyms`, `x11_keysymdef` | Remove C bindings after cutover; relocate `x11_keysymdef` constants into `Floria.X11.KeySyms` |
| `xcb/floria.xcb.render.pictures.pas` | `xcb`, `xcb_render` | `Floria.X11.Render` + `Floria.X11.Render.Pictures` |
| `xcb/floria.xcb.wm.pas` | `xcb`, `xcb_cursor`, `xcb_ewmh`, `xcb_icccm`, `xcb_randr`, `xcb_shape`, `x11_keysymdef` | `Floria.X11.WM` built on `Floria.X11.*` |
| `xcb/floria.xcb.wm.compositor.pas` | `xcb`, `xcb_composite`, `xcb_damage`, `xcb_xfixes` | `Floria.X11.WM.Compositor` built on `Floria.X11.*` |
| `toolkit/floria.toolkit.backend.x11.pas` | `xcb`, `xcb_keysyms`, `xcb_cursor`, `xcb_icccm`, `xcb_shape`, `x11_keysymdef` | Pure-Pascal `Floria.X11.*` backend inside `Floria.Toolkit.Backend.X11` |
| `toolkit/floria.toolkit.app.pas` | `xcb`, `xcb_keysyms` | `Floria.X11.Wire`, `Floria.X11.Core`, `Floria.X11.Keyboard` |
| `toolkit/floria.toolkit.backend.egl.pas` | `xcb` + runtime `dlopen('libX11.so.6')` (`XOpenDisplay`) | Decouple `xcb`; Stage A keeps lazy `libX11.so.6` for GPU EGL surface, Stage B moves to `GBM`/`DMA-BUF` + `DRI3` + `Present` |
| `build.sh`, `toolkit/project.xml`, `xcb/project.xml` | `LIBRARY_PATH` / `LD_LIBRARY_PATH` symlink probing for `libxcb-*.so` | Remove `libxcb*` symlink plumbing after migration |

---

## Target Architecture

All pure-Pascal X11 units reside in a dedicated `x11/` (`floria-x11`) module sitting directly above `core/` (`floria-core`) and `image/` (`floria-image`):

```
                    ┌───────────────────────────────────┐
                    │          floria-toolkit           │
                    │  App, Backend.X11, Backend.EGL    │
                    └─────────┬───────────────┬─────────┘
                              │               │
             ┌────────────────▼───┐       ┌───▼──────────────────┐
             │     floria-x11     │       │   floria-gpu (EGL)   │
             │  WM, Compositor,   │       │  Stage A: XOpenDpy   │
             │  Render, RandR,    │       │  Stage B: GBM+DMA-BUF│
             │  ICCCM/EWMH,       │       └──────────────────────┘
             │  Keyboard/Cursor,  │
             │  SHM/Shape/XFixes, │
             │  DRI3/Present      │
             └────────┬───────────┘
                      │
             ┌────────▼───────────┐
             │   Floria.X11.Wire  │
             │  TX11Connection,   │
             │  Auth, Sequence64, │
             │  Cookies, FD Pass  │
             └────────┬───────────┘
                      │
             ┌────────▼───────────┐
             │     floria-core    │
             └────────────────────┘
```

### Design Invariants

1. **Direct Byte Buffers with ARC**: Protocol requests are serialized into `TBytes` / `TX11PacketWriter` buffers; decoded replies and events are value records (`TX11RawError`, `TX11Event`, `TX11Geometry`, etc.) with no C-heap pointers requiring `libc` `free()`.
2. **Asynchronous Pipelining and Write Batching**: Void and checked requests queue in `FWriteBuf` and flush together on buffer threshold (`48 KiB`), explicit `Flush()`, or reply wait (`AwaitReply()`), preserving XCB's single-round-trip atom/query batching characteristics.
3. **64-Bit Sequence Wraparound Guard**: Because X11 replies and events carry only 16-bit sequence numbers, `TX11Connection` tracks `FNextSeq` and `FLastSyncSeq` in `UInt64` and automatically emits a discarded `GetInputFocus` round-trip every 32,768 requests so widening remains unambiguous.
4. **POSIX/libc Strategy**: Production desktop applications retain standard dynamic linking (`libc.so.6`, `libdl.so.2`) so GPU (`libEGL`, `libGLESv2`) and system libraries continue to load via `dlopen`. A separate freestanding `--static` (`libc`-free) build target remains optional for standalone software-rendered tools that do not import `Floria.DynLib`.

---

## Phased Engineering Breakdown

### Phase 1: Promote Core Wire Transport to `x11/` (`floria-x11`)

**Goal**: Establish `x11/project.xml` in the reactor (`floria-x11`) and graduate the verified POC units (`Floria.X11.Auth`, `Floria.X11.Wire`, `Floria.X11.Core`) with unit tests matching `core/` conventions.

- Add connection lifecycle hardening:
  - TCP fallback (`host:display` and `unix` vs numeric IPv4/IPv6 connections if `$DISPLAY` uses TCP) alongside Unix domain sockets.
  - Non-blocking partial write buffering in `Flush()` (`EAGAIN` drain without blocking event pumps when large `PutImage` bursts saturate the socket send buffer).
  - Clean disconnection state (`FConnected := False`) on socket `EOF` (`read = 0`) or fatal `errno` outside `EINTR`/`EAGAIN`.
  - Complete `X11QueryExtension` async batch helper (`QueryExtensionsBatch`) so startup queries `MIT-SHM`, `BIG-REQUESTS`, `RENDER`, `SHAPE`, `XFIXES`, `RANDR`, `COMPOSITE`, `DAMAGE`, `XKEYBOARD`, `DRI3`, and `Present` in a single round-trip.
- Add Pascal unit tests in `x11/src/test/pascal/` covering:
  - `ParseX11Display` edge cases (`:0`, `:1.2`, `localhost:10.0`, `/tmp/launch-.../org.x:0`).
  - Binary `.Xauthority` record parsing with synthetic in-memory/temp files (wildcards, local family `256`, internet family `0`, multi-display selection).
  - `TX11PacketWriter` alignment padding, `WidenSeq` 16-bit wraparound arithmetic, and live `DISPLAY` tests gated by `FLORIA_DISPLAY_TESTS` / `FLORIA_REQUIRE_DISPLAY` matching [testing.md](testing.md).
- **Exit Gate**: `floria-x11` builds as a workspace module, passes all unit and `DISPLAY` tests, and `ldd` on its test runner shows zero `libxcb*` imports when linking only `floria-x11`.

---

### Phase 2: Toolkit X11 Client Protocols (`ICCCM`, `EWMH`, Clipboard, `XDND`, Keyboard, Cursor)

**Goal**: Cover every X11 client capability currently required by `Floria.Toolkit.App` and `Floria.Toolkit.Backend.X11`, replacing `libxcb-icccm`, `libxcb-keysyms`, `libxcb-cursor`, and `libxcb-shape` client calls.

| Unit | Protocol Scope | Notes |
|---|---|---|
| `Floria.X11.KeySyms` | Keysym constants (`XK_*`) | Migrated directly from `bindings/src/main/pascal/x11_keysymdef.pas` (pure Pascal `const` declarations, zero external C library). |
| `Floria.X11.Keyboard` | Core `GetKeyboardMapping`, `GetModifierMapping`, `MappingNotify`, `XKB` `UseExtension` / `StateNotify` | Translates raw X11 `(keycode, state)` to X11 keysyms and UTF-8 characters (`xcb_keysyms` replacement). Tracks CapsLock/NumLock/Shift/Alt/Super modifier masks cleanly. |
| `Floria.X11.ICCCM` | `WM_NAME`, `WM_ICON_NAME`, `WM_HINTS`, `WM_NORMAL_HINTS` (size/min/max/aspect/gravity), `WM_CLASS`, `WM_PROTOCOLS` (`WM_DELETE_WINDOW`, `WM_TAKE_FOCUS`), `WM_TRANSIENT_FOR` | Pure property encoders/decoders over `ChangeProperty` / `GetProperty`. |
| `Floria.X11.EWMH` | `_NET_WM_NAME`, `_NET_WM_ICON`, `_NET_WM_WINDOW_TYPE*`, `_NET_WM_STATE*` (maximized, fullscreen, modal, above, skip taskbar/pager), `_NET_WM_MOVERESIZE`, `_NET_WORKAREA`, `_NET_FRAME_EXTENTS`, `_NET_WM_PING` | Eliminates `libxcb-ewmh` across both clients and WM. |
| `Floria.X11.Selection` | `SetSelectionOwner`, `GetSelectionOwner`, `ConvertSelection`, `SelectionRequest`, `SelectionNotify`, `INCR` multi-chunk transfer, `UTF8_STRING` / `TARGETS` clipboard, `XdndAware` / `XdndEnter` / `XdndPosition` / `XdndStatus` / `XdndDrop` / `XdndFinished` | Supports clipboard read/write and drag-and-drop without C structs. |
| `Floria.X11.Shape` | `SHAPE` extension wire (`ShapeRectangles`, `ShapeMask`, `ShapeInput`) | Used by `TFtX11Window` for rounded/custom window masks and click-through regions. |
| `Floria.X11.XFixes` | `XFixes` wire (`QueryVersion`, `CreateRegion`, `DestroyRegion`, `HideCursor`, `ShowCursor`, `SelectSelectionInput`, `SetCursorName`) | Supports clipboard change notification and cursor hiding. |
| `Floria.X11.Render` | `RENDER` wire (`QueryVersion`, `QueryPictFormats`, `CreatePicture`, `FreePicture`, `Composite`, `FillRectangles`, `SetPictureTransform`, `SetPictureFilter`, `CreateCursor`) | Core prerequisite for Xcursor RGBA cursors (`CreateCursor`) and `Floria.X11.Render.Pictures`. |
| `Floria.X11.Cursor` | Xcursor binary file parser (`~/.icons`, `$XCURSOR_PATH`, `/usr/share/icons`) + `RENDER` ARGB `CreateCursor` | Parses `Xcur` magic headers, resolves size variants/animations, uploads pixels to a server `Pixmap` + `Picture`, and calls `Render.CreateCursor` (replaces `libxcb-cursor`). Falls back to core `CreateGlyphCursor` on missing theme icons. |

- **Exit Gate**: An isolated pure-Pascal X11 window test demonstrates keyboard text input, clipboard copy/paste (`UTF8_STRING`), themed cursor switching (`left_ptr`, `xterm`, `hand2`, `sb_h_double_arrow`), shaped transparency masks, and `WM_DELETE_WINDOW` using zero `libxcb*` bindings.

---

### Phase 3: Toolkit Window Backend Cutover (`Floria.Toolkit`)

**Goal**: Switch `Floria.Toolkit.App` and `Floria.Toolkit.Backend.X11` from `xcb*` to `Floria.X11.*` and remove `libxcb` from software-rendered toolkit apps.

1. **Refactor `Floria.Toolkit.Backend.X11` (`TFtX11Window`)**:
   - Replace `Pxcb_connection_t` and `xcb_window_t` handles with `TX11Connection` and `UInt32` resource IDs (`TX11Window`).
   - Replace `xcb_poll_for_event` / `xcb_wait_for_event` / `libc_poll` multiplexing with `TX11Connection.PollRawEvent` / `WaitRawEvent` + `Fd` polling (`pollfd`).
   - Replace `xcb_put_image` software pixel uploads with `X11ShmPutImage` (when `MIT-SHM` 1.2 is present) or `X11PutImageZPixmap` fallback, using `Floria.X11.Core`.
   - Port clipboard, `XDND` handlers, `_MOTIF_WM_HINTS`, `ConfigureRequest`/`ConfigureNotify` tracking, DPI/screen metrics (`DefaultScreen` + optional `RandR`), and `Shape` masks to `Floria.X11.*`.
2. **Refactor `Floria.Toolkit.App`**:
   - Migrate display open/close, keycode lookup (`Floria.X11.Keyboard`), clipboard selection ownership/event pump, and screen dimension queries to `Floria.X11.*`.
   - Update `toolkit/project.xml` dependency from `floria-bindings` + `floria-xcb` to `floria-x11`.
3. **Verify `Floria.Toolkit.Backend.EGL` compatibility (Stage A)**:
   - Update `TFtEGLWindow` (which inherits from `TFtX11Window`) to stop importing `xcb` while keeping `AcquireXDisplay()` (`SafeLoadLibrary('libX11.so.6')` -> `XOpenDisplay(nil)`) so `eglCreateWindowSurface(FEGLDisplay, Config, EGLNativeWindowType(FWindow), ...)` continues to work with hardware OpenGL/EGL drivers.
   - Note: `eglCreateWindowSurface` takes the XID (`UInt32` zero-extended to `EGLNativeWindowType`), which stays valid regardless of whether `FWindow` was created via `Floria.X11.*` or `libxcb` — verify visual/depth alignment (`eglGetConfigAttrib(..., EGL_NATIVE_VISUAL_ID, ...)` matches the `CreateWindow` visual ID on root/32-bit ARGB visuals!).
4. **Update downstream toolkit apps (`filesama`, `consolesama`, `configsama`, `blaise-updater`)**:
   - Confirm software-mode execution (`FLORIA_BACKEND=cpu` or headless/Xvfb) runs with `ldd` showing zero `libxcb*` and zero `libX11` loaded.
- **Exit Gate**: Full `toolkit` test suite (`./TestRunner`) and `filesama`/`configsama`/`consolesama` run cleanly on `Floria.X11.*` without `LD_LIBRARY_PATH` `libxcb-*.so` symlinks.

---

### Phase 4: Window Manager & Compositor Extensions (`RandR`, `Composite`, `Damage`, `WM`)

**Goal**: Port `floria-xcb` (`Floria.XCB.Render.Pictures`, `Floria.XCB.WM`, `Floria.XCB.WM.Compositor`) to `Floria.X11.*` so `shellsama` and desktop compositor features also have zero `libxcb*` dependencies.

| Unit | Wire / Feature Scope |
|---|---|
| `Floria.X11.RandR` | `GetScreenResourcesCurrent`, `GetCrtcInfo`, `GetOutputInfo`, `GetOutputPrimary`, `SelectInput` (`CRTCChangeNotify`, `OutputChangeNotify`), `SetScreenSize`, `SetCrtcConfig`. |
| `Floria.X11.Composite` | `QueryVersion`, `RedirectWindow`, `RedirectSubwindows`, `UnredirectWindow`, `CreateRegionFromBorderClip`, `NameWindowPixmap`, `GetOverlayWindow`, `ReleaseOverlayWindow`. |
| `Floria.X11.Damage` | `QueryVersion`, `Create`, `Destroy`, `Subtract`, `Add`, and `DamageNotify` event decoding (using dynamic `FirstEvent + 0`). |
| `Floria.X11.Render.Pictures` | `Floria.X11` implementation of `X11RenderCompositeScaled` and `X11RenderPixmapToImage` on top of `Floria.X11.Render` and `Floria.X11.Wire`. |
| `Floria.X11.WM` | Port `Floria.XCB.WM` (`SubstructureRedirect`, frame reparenting, client state machines, virtual desktops, workspace switching, move/resize grabs, ICCCM/EWMH/RandR/Shape/XRender integration). |
| `Floria.X11.WM.Compositor` | Port `Floria.XCB.WM.Compositor` (`Composite.NameWindowPixmap`, `Damage` incremental tracking, `XFixes` region subtraction, overlay presentation, backdrop blur / opacity / shadow metadata). |

- **Exit Gate**: All `floria-x11` WM, compositor, and render-picture unit/integration tests pass under `Xvfb` / `XLibre`, matching `xcb/` test coverage prior to retirement of `xcb/` and `bindings/`.

---

### Phase 5: Optional Zero-`libX11` GPU Presentation (`DRI3` + `Present` + `GBM`/`DMA-BUF`)

**Goal**: Eliminate the final runtime `dlopen('libX11.so.6')` (`XOpenDisplay`) in `Floria.Toolkit.Backend.EGL` when GPU acceleration is enabled.

1. **X11 Extensions**:
   - `Floria.X11.DRI3`: `QueryVersion`, `Open` (returns render node DRM FD via `SCM_RIGHTS` receive path — extend `TX11Connection` read side with `recvmsg` + `CMSG_FIRSTHDR`/`SCM_RIGHTS` FD array!), `PixmapFromBuffer` (1.0) / `PixmapFromBuffers` (1.2 multi-planar + modifiers).
   - `Floria.X11.Present`: `QueryVersion`, `SelectInput` (`CompleteNotify`, `IdleNotify`), `Pixmap` (tear-free VSync page-flip / copy presentation synchronized to vblank MSC).
2. **Offscreen EGL -> DMA-BUF Export**:
   - Initialize EGL over `EGL_PLATFORM_GBM_KHR` (DRM render node FD from `DRI3.Open`) or `EGL_PLATFORM_DEVICE_EXT`, create offscreen FBO/texture target, export `EGLImageKHR` via `eglExportDMABUFImageMESA` (`MESA_image_dma_buf_export`), attach buffer to an X11 `Pixmap` via `DRI3.PixmapFromBuffers`, and present frames via `Present.Pixmap`.
   - Maintain swapchain ring (2-3 buffers tracked via `Present.IdleNotify` events) so GPU rendering never blocks on client-side buffer reuse.
   - Retain Stage A `XOpenDisplay` path as fallback when `DRI3`/`Present`/`MESA_image_dma_buf_export` is unavailable (e.g., Xvfb or proprietary drivers lacking `MESA_image_dma_buf_export`).
- **Exit Gate**: GPU-accelerated toolkit windows render at monitor refresh rate via `Present` + `DRI3` with `ldd` and `/proc/<pid>/maps` confirming zero `libxcb*` and zero `libX11` loaded at runtime.

---

### Phase 6: Deprecation, Build Cleanup, and Repo Invariants

**Goal**: Remove `bindings/` (`xcb*`) and `xcb/` (`floria-xcb`) once all consumers (`florialib` and `shellsama`) have cut over.

1. **Cleanup**:
   - Remove `xcb/` and `bindings/` from root `project.xml` (or retire `xcb*` units from `bindings/` while preserving non-XCB shared bindings if any remain).
   - Remove `libxcb-*.so` symlink creation/lookup logic from `build.sh` and `docs/testing.md`.
   - Remove `tools/x11poc` once superseded by production `x11/` (`floria-x11`) units and examples.
2. **Static / `libc`-Free Option (CLI / Standalone Utilities Only)**:
   - As evaluated separately, desktop GUI apps keep `libc.so.6` + `libdl.so.2` for GPU/font dynamic libraries. For standalone headless tools or software-rendered utilities that do not import `Floria.DynLib`, an optional `Floria.X11.Syscall` unit can bind the remaining 5 Linux x86_64 syscalls (`socket`, `connect`, `sendmsg`, `memfd_create`, `uname`) alongside Blaise's `--static` (`runtime.syscall.linux`) runtime.
3. **Repository Guards (`scripts/check-repo.py`)**:
   - Enforce zero `xcb` / `libxcb*` imports across production `florialib` modules (`toolkit/`, `x11/`, `gpu/`), mirroring existing guards for `agg_*` and `libfreetype`.
   - Update `docs/index.md`, `README.md`, `docs/xcb.md` (replaced by `docs/x11.md`), and `docs/wm.md`.
- **Exit Gate**: Full `./build.sh blaise` reactor compile and test suite pass without any `libxcb*` packages or `.so` symlinks installed on the build host, and `scripts/check-repo.py` exits `0`.
