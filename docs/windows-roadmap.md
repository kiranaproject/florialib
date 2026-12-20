# Windows (Win32 x86_64) Platform Roadmap

> [!NOTE]
> Status: Phases 1–6 implemented and verified under Linux and `wine-11.0`
> (`windows-x86_64`). Interactive QEMU/KVM Windows 10/11 VM checks remain an
> optional manual visual verification step. Linux windowing remains strictly
> native X11 (`floria-x11`); Windows support adds a sibling Win32 target
> (`windows-x86_64`) sharing the same CPU rasterizer, font engine, CSS/DOM/SVG
> stack, widgets, and FTML runtime.

This specification defines the engineering plan to add native Windows (`windows-x86_64`) compilation, runtime support, and verification to `florialib` from a Linux development host.

---

## Scope and Platform Strategy

`florialib` is currently structured as an 11-module PasBuild reactor (`149` library units) built with the Blaise compiler. Because Blaise supports native cross-compilation (`--target windows-x86_64`) and `florialib` already eliminates external C dependencies for vector rasterization (`Floria.Canvas.CPU`), image codecs (`floria-image`), and font parsing/rasterization (`Floria.Font.Engine`), the majority of the codebase is OS-independent Object Pascal.

Platform-specific boundaries follow two rules:

1. **Linux stays X11-only**: All Linux windowing, compositor, and GPU presentation remain on `floria-x11` and `Floria.Toolkit.Backend.X11` / `EGL`.
2. **Windows uses a dedicated `win32/` (`floria-win32`) module**: Win32 FFI bindings and key translation mirror `x11/` (`floria-x11`) as a sibling reactor module. On non-Windows targets, `win32/` units compile as empty `{$IFDEF WINDOWS}` stubs; on Windows targets, POSIX/X11 implementation units in `x11/` compile as empty `{$IFNDEF WINDOWS}` stubs so the full reactor builds cleanly on every host.

---

## Linux-Hosted Development and Verification Workflow

Developing and validating Windows targets from a Linux workstation uses three verification tiers:

| Tier | Tooling | Purpose |
|---|---|---|
| Tier 1: Cross-compile | `blaise --target windows-x86_64` via PasBuild `<profile id="windows">` | Zero-MinGW `.exe` compilation directly on Linux for every module and test runner. |
| Tier 2: Fast local execution | `wine` (`wine-11.0`) via `scripts/windows-test.sh wine` | Sub-second execution of headless test runners (`core` through `ftml`) and smoke checks for GDI blitting, input events, and timers. |
| Tier 3: Real Windows validation | Local QEMU/KVM Windows VM (`scripts/windows-test.sh vm`) and GitHub Actions `windows-latest` | Verification of Win32 areas where Wine differs from Windows: per-monitor DPI scaling, DWM custom titlebars (`extendedClientArea`), IMM32 IME composition, clipboard/drag-and-drop, and WGL/OpenGL drivers. |

---

## Current Linux / POSIX Coupling Audit

| Module / Unit | Current Linux / POSIX Assumption | Windows Target Adjustment |
|---|---|---|
| `core/` ([`floria.dynlib.pas`](../core/src/main/pascal/floria.dynlib.pas)) | `dlopen`, `dlsym`, `dlclose` (`external 'dl'`) | Add `{$IFDEF WINDOWS}` bindings to `LoadLibraryA`, `GetProcAddress`, `FreeLibrary` in `kernel32.dll`; verify LLP64 `clong`/`culong` width (`Int32`/`UInt32` on Windows vs `Int64`/`UInt64` on Linux x86_64). |
| `path/`, `image/`, `dom/`, `canvas/`, `svg/` | Pure Object Pascal, zero `external` C bindings | No platform code changes expected once `floria-core` builds for `windows-x86_64`. |
| `text/` ([`floria.font.pas`](../text/src/main/pascal/floria.font.pas), [`floria.text.emoji.pas`](../text/src/main/pascal/floria.text.emoji.pas), [`floria.text.harfbuzz.pas`](../text/src/main/pascal/floria.text.harfbuzz.pas)) | `fc-match` subprocess queries, `/usr/share/fonts/...` paths, `libharfbuzz.so.0` | Scan `%WINDIR%\Fonts` and `%LOCALAPPDATA%\Microsoft\Windows\Fonts`, map generic families to standard Windows fonts, and probe `libharfbuzz-0.dll` optionally. |
| `x11/` (`floria-x11`) | POSIX `external 'c'` (`socket`, `poll`, `mmap`, `memfd_create`, `pipe`, `gethostname`) | Guard POSIX/X11 implementation units with `{$IFNDEF WINDOWS}` while preserving valid `unit` headers for PasBuild and `scripts/check-repo.py`. |
| `toolkit/` backend seam ([`floria.toolkit.app.pas`](../toolkit/src/main/pascal/floria.toolkit.app.pas), [`floria.toolkit.pas`](../toolkit/src/main/pascal/floria.toolkit.pas), [`floria.toolkit.backend.x11.pas`](../toolkit/src/main/pascal/floria.toolkit.backend.x11.pas), [`floria.toolkit.backend.egl.pas`](../toolkit/src/main/pascal/floria.toolkit.backend.egl.pas)) | `TFtApp`, `Floria.Toolkit`, and `Floria.Toolkit.FTML` directly import `Backend.X11` and `Backend.EGL`; shared timer scheduler and `TFtHintWindow` reside in `Backend.X11` | Introduce `Floria.Toolkit.Backend` platform dispatcher hosting the shared timer scheduler and `TFtHintWindow`, dispatching to `Backend.X11`/`EGL` on Linux and `Backend.Win32` on Windows. |
| `toolkit/` filesystem paths ([`floria.toolkit.dialogs.pas`](../toolkit/src/main/pascal/floria.toolkit.dialogs.pas), [`floria.toolkit.theme.pas`](../toolkit/src/main/pascal/floria.toolkit.theme.pas)) | `HOME` environment variable, hardcoded `'/'` root and separators, `/proc/mounts` | Keep the Floria custom file dialog; add `USERPROFILE` fallback, `PathDelim` normalization, and Windows drive-letter root enumeration (`GetLogicalDrives`). |
| `gpu/` ([`floria.gl.pas`](../gpu/src/main/pascal/floria.gl.pas), [`floria.egl.pas`](../gpu/src/main/pascal/floria.egl.pas)) | `libGL.so.1`, `libEGL.so.1`, `libGLESv2.so.2` | Start Windows with CPU GDI presentation first; add WGL (`opengl32.dll`) or ANGLE EGL (`libEGL.dll` / `libGLESv2.dll`) in Phase 5. |
| `tools/bench/` ([`bench.suites.pas`](../tools/bench/src/main/pascal/bench.suites.pas)) | `clock_gettime` (`external 'c'`) | Use `QueryPerformanceCounter` / `GetTickCount64` under `{$IFDEF WINDOWS}`. |

---

## Target Architecture

`floria-win32` (`win32/`) sits alongside `floria-x11` (`x11/`), and `Floria.Toolkit.Backend` selects the active windowing backend at compile time while keeping `TFtCustomWindow` and all widget units platform-independent:

```
                    ┌──────────────────────────────────────────┐
                    │              floria-toolkit              │
                    │  App, Widgets, Dialogs, CSS, FTML host   │
                    └────────────────────┬─────────────────────┘
                                         │
                    ┌────────────────────▼─────────────────────┐
                    │          Floria.Toolkit.Backend          │
                    │  Dispatcher, timer scheduler, HintWindow │
                    └──────────┬────────────────────┬──────────┘
                               │                    │
                   {$IFNDEF WINDOWS}         {$IFDEF WINDOWS}
                               │                    │
               ┌───────────────▼────┐          ┌────▼───────────────────┐
               │ Backend.X11 + EGL  │          │ Backend.Win32 (+ WGL)  │
               │ TFtX11Window, EGL  │          │ TFtWin32Window, GDI    │
               └─────────┬──────────┘          └──────────┬─────────────┘
                         │                                │
               ┌─────────▼──────────┐          ┌──────────▼─────────────┐
               │     floria-x11     │          │      floria-win32      │
               │ Async X11 wire, WM │          │ User32, Gdi32, Kernel32│
               └─────────┬──────────┘          │ Dwm, Imm32, KeyMap     │
                         │                     └──────────┬─────────────┘
                         └───────────────┬────────────────┘
                                         │
                              ┌──────────▼──────────┐
                              │     floria-core     │
                              │ Floria.DynLib (OS)  │
                              └─────────────────────┘
```

### Design Invariants

1. **Single Widget KeySym and Modifier Contract**: Existing widgets test X11 KeySym constants (`$FF0D` Return, `$FF08` BackSpace, `$FF1B` Escape, `$FF51`–`$FF54` arrows, `$FF09` Tab, `$FFFF` Delete, `$FF50`/`$FF57` Home/End, `$FF55`/`$FF56` PageUp/PageDown) and modifier bits (`Shift=$01`, `CapsLock=$02`, `Control=$04`, `Alt=$08`, `Super=$40`). `Floria.Win32.KeyMap` translates Win32 `VK_*` virtual keys and `WM_CHAR` UTF-16 code units (including surrogate pairs) into this same canonical keysym, modifier bitmask, and UTF-8 character string so widgets require no platform branches.
2. **Zero-Copy BGRA Presentation**: `TFloriaCanvasCPU` renders into a 32-bit premultiplied BGRA pixel buffer, matching Windows top-down 32-bit `BITMAPINFO` (`biHeight = -Height`, `biBitCount = 32`, `BI_RGB`) directly via `StretchDIBits` or `CreateDIBSection` + `BitBlt` with no channel swizzling.
3. **Floria File Dialog Across Platforms**: File and directory selection on Windows uses the existing Floria custom file dialog (`Floria.Toolkit.Dialogs`) adapted for Windows drive roots and path delimiters, ensuring consistent theming, filtering, and keyboard behavior without COM shell dialog coupling.
4. **Standard OS DLL Imports Only**: Production Windows builds import only built-in system DLLs (`kernel32.dll`, `user32.dll`, `gdi32.dll`, `imm32.dll`, `dwmapi.dll`, `shell32.dll`, `opengl32.dll`) with zero bundled third-party runtime DLLs required.
5. **Cross-Host Reactor Integrity**: Every unit in `win32/` and `x11/` keeps its `unit <Name>;`, `interface`, `implementation`, and `end.` declarations outside `{$IFDEF}` guards so `scripts/check-repo.py` and PasBuild unit discovery succeed on both Linux and Windows hosts.

---

## Phased Engineering Breakdown

### Phase 1: Cross-Compilation Harness and Headless Core Modules

**Goal**: Enable repeatable Linux-to-Windows cross-compilation and `wine` test execution for all OS-independent modules (`core`, `path`, `image`, `dom`, `canvas`, `svg`, and `floriajs`).

- **Build configuration and runner**:
  - Add `<profile id="windows">` passing `--target windows-x86_64` in root [`project.xml`](../project.xml).
  - Add `scripts/windows-test.sh` supporting:
    - `build [module...]`: cross-compiles module test runners to `target/windows/<module>/<module>-tests.exe`.
    - `wine [module...]`: cross-compiles and runs test runners under `WINEDEBUG=-all wine`.
    - `vm [module...]`: optional SSH runner targeting a local QEMU/KVM Windows guest.
- **Core OS abstraction (`floria-core`)**:
  - Update [`floria.dynlib.pas`](../core/src/main/pascal/floria.dynlib.pas) with `{$IFDEF WINDOWS}` bindings to `LoadLibraryA`, `GetProcAddress`, and `FreeLibrary` from `kernel32.dll`.
  - Verify `clong`/`culong` (`Int32`/`UInt32` on Windows x86_64 LLP64) and `RunCommand` (`IO.Process`) behavior on Windows.
- **Benchmark timing**:
  - Update [`bench.suites.pas`](../tools/bench/src/main/pascal/bench.suites.pas) to use `QueryPerformanceCounter` / `GetTickCount64` under `{$IFDEF WINDOWS}`.
- **Exit Gate**: `core`, `path`, `image`, `dom`, `canvas`, `svg`, and `floriajs` cross-compile with `--target windows-x86_64` and pass 100% of their unit tests under `wine-11.0`, with zero regressions on Linux `./build.sh test`.

---

### Phase 2: Windows Font Discovery and Text Pipeline (`floria-text`)

**Goal**: Make first-party font loading, fallback resolution, BiDi, and emoji rendering work natively on Windows without `fc-match` or `/usr/share/fonts`.

- **Font path and family resolution** ([`floria.font.pas`](../text/src/main/pascal/floria.font.pas)):
  - Under `{$IFDEF WINDOWS}`, bypass `fc-match` and resolve fonts from `%WINDIR%\Fonts` and `%LOCALAPPDATA%\Microsoft\Windows\Fonts` (plus Wine's font directories when running under Wine).
  - Map generic families and styles (regular, bold, italic, bold-italic) to standard Windows font files:
    - `Sans` / `Sans-Serif` -> `segoeui.ttf` / `arial.ttf` / `tahoma.ttf`
    - `Serif` -> `georgia.ttf` / `times.ttf`
    - `Monospace` -> `consola.ttf` / `cour.ttf`
    - CJK fallbacks -> `YuGothR.ttc`, `meiryo.ttc`, `msyh.ttc`, `malgun.ttf`, `msgothic.ttc`
- **Color emoji and optional HarfBuzz**:
  - Add `%WINDIR%\Fonts\seguiemj.ttf` to [`floria.text.emoji.pas`](../text/src/main/pascal/floria.text.emoji.pas).
  - Probe `libharfbuzz-0.dll` and `harfbuzz.dll` in [`floria.text.harfbuzz.pas`](../text/src/main/pascal/floria.text.harfbuzz.pas), falling back cleanly to the built-in shaper when absent.
- **Exit Gate**: `floria-text` unit tests (including `Floria.Font.Engine`, paragraph wrapping, and BiDi) pass under `wine-11.0` without invoking `fc-match`.

---

### Phase 3: Backend Dispatcher, `win32/` Module, and Minimal Win32 CPU Backend

**Goal**: Establish `win32/` (`floria-win32`), decouple `floria-toolkit` and `floria-ftml` from direct X11/EGL imports, and bring up interactive CPU-rendered Win32 windows.

1. **Extract `Floria.Toolkit.Backend` dispatcher**:
   - Move platform-independent scheduling (`AdvanceTimerDeadline`, `WaitBudgetMs`, `FtSetTickCallback`, `FtSetTimer`, `FtRegisterRuntimeTick`, `FtUnregisterRuntimeTick`) and `TFtHintWindow` / `FtShowHint` / `FtHideHint` into `Floria.Toolkit.Backend`.
   - Export unified backend symbols (`TFtWindow`, `FtBackendInit`, `FtBackendMainLoop`, `FtBackendProcessEvents`, `FtBackendQuit`, `FtBackendCleanup`, `FtGetScreenWidth`, `FtGetScreenHeight`, `FtGetKeyboardModifiers`, `FtSetClipboardText`, `FtGetClipboardText`).
   - Update [`floria.toolkit.app.pas`](../toolkit/src/main/pascal/floria.toolkit.app.pas), [`floria.toolkit.pas`](../toolkit/src/main/pascal/floria.toolkit.pas), and [`floria.toolkit.ftml.pas`](../ftml/src/main/pascal/floria.toolkit.ftml.pas) to use `Floria.Toolkit.Backend`, gating X11-specific accessors (`X11Connection`, `X11Screen`, `X11KeySymbols`, `TFtX11Window`, `TFtEGLWindow`) under `{$IFNDEF WINDOWS}`.
   - Guard POSIX units in `x11/` with `{$IFNDEF WINDOWS}`.

2. **Create `win32/` (`floria-win32`) reactor module**:

| Unit | Scope |
|---|---|
| `Floria.Win32.Types` | Win64 handle types (`HWND`, `HDC`, `HINSTANCE`, `HCURSOR`, `HGLOBAL`), `WNDCLASSEXW`, `MSG`, `RECT`, `POINT`, `PAINTSTRUCT`, `BITMAPINFOHEADER`, `TRACKMOUSEEVENT`, UTF-8 <-> UTF-16 (`WideString` / `PWideChar`) helpers. |
| `Floria.Win32.Kernel32` | `GetModuleHandleW`, `GlobalAlloc`/`GlobalLock`/`GlobalUnlock`, `GetLogicalDrives`, `QueryPerformanceCounter`, `QueryPerformanceFrequency`. |
| `Floria.Win32.User32` | Window registration/lifecycle (`RegisterClassExW`, `CreateWindowExW`, `DestroyWindow`, `DefWindowProcW`, `ShowWindow`, `SetWindowTextW`, `SetWindowPos`, `MoveWindow`, `GetClientRect`, `GetWindowRect`, `ClientToScreen`, `ScreenToClient`), message loop (`PeekMessageW`, `MsgWaitForMultipleObjects`, `TranslateMessage`, `DispatchMessageW`, `PostQuitMessage`, `PostMessageW`), input/capture (`SetCapture`, `ReleaseCapture`, `TrackMouseEvent`, `GetKeyState`, `GetAsyncKeyState`), cursors (`LoadCursorW`, `SetCursor`), clipboard (`OpenClipboard`, `CloseClipboard`, `EmptyClipboard`, `GetClipboardData`, `SetClipboardData`), screen/DPI metrics (`GetSystemMetrics`, `GetDpiForWindow`, `SetProcessDpiAwarenessContext`). |
| `Floria.Win32.Gdi32` | `BeginPaint`, `EndPaint`, `GetDC`, `ReleaseDC`, `StretchDIBits`, `CreateCompatibleDC`, `CreateDIBSection`, `SelectObject`, `BitBlt`, `DeleteObject`, `DeleteDC`. |
| `Floria.Win32.KeyMap` | Pure Pascal translation from Win32 `VK_*` + `lParam` + `GetKeyState` modifiers + `WM_CHAR` UTF-16 surrogate pairs to canonical Floria KeySyms, modifier masks, and UTF-8 text. |

3. **Implement `Floria.Toolkit.Backend.Win32` (`TFtWin32Window`)**:
   - Subclass `TFtCustomWindow`, registering a single `FloriaWindow` Win32 class with per-window pointer lookup (`GWLP_USERDATA` or handle map).
   - Present dirty rectangles from `FPixelBuffer` (`TFloriaCanvasCPU`) via top-down 32-bit `StretchDIBits` on `WM_PAINT` and `Repaint()`.
   - Run `FtBackendMainLoop` with `MsgWaitForMultipleObjects` using `WaitBudgetMs` so idle windows wake at timer/animation deadlines without busy-spinning.
   - Implement mouse buttons, wheel (`WM_MOUSEWHEEL`, `WM_MOUSEHWHEEL`), hover/leave (`TrackMouseEvent` + `WM_MOUSELEAVE`), keyboard/text input, system cursors (`WM_SETCURSOR`), `CF_UNICODETEXT` clipboard, `ShowModal`, and `BeginWindowMove` / `BeginWindowResize` (`ReleaseCapture` + `WM_NCLBUTTONDOWN` / `HTCAPTION` / `HTBOTTOMRIGHT`).

- **Exit Gate**: Full `florialib` reactor (12 modules including `win32/`) builds cleanly on Linux (`./build.sh test` passes) and cross-compiles for `windows-x86_64`; non-X11 `floria-toolkit` and `floria-ftml` tests pass under `wine-11.0`, and `blaise-updater.exe` renders and handles clicks, typing, scrolling, and resize under `wine-11.0`.

---

### Phase 4: Windows Desktop Integration, IME, and File Dialog Parity

**Goal**: Achieve desktop fidelity on real Windows 10/11 across HiDPI, dark mode, extended client areas, IME input, popups, drag-and-drop, and file browsing.

- **DPI and monitor scaling**:
  - Enable `DPI_AWARENESS_CONTEXT_PER_MONITOR_AWARE_V2` during `FtBackendInit()`.
  - Track `GetDpiForWindow` / `WM_DPICHANGED`, updating logical coordinates and `FtSetScreenDPI` cleanly.
- **Extended client area and DWM integration** (`Floria.Win32.Dwm`):
  - Bind `dwmapi.dll` (`DwmExtendFrameIntoClientArea`, `DwmSetWindowAttribute`) dynamically so startup degrades cleanly on older systems or Wine.
  - Support `ExtendedClientArea` (`WM_NCCALCSIZE`, `WM_NCHITTEST`, `WindowControlsInset`), dark titlebar attribute (`DWMWA_USE_IMMERSIVE_DARK_MODE`), Windows 11 rounded corners (`DWMWA_WINDOW_CORNER_PREFERENCE`), and per-window opacity (`WS_EX_LAYERED` + `SetLayeredWindowAttributes`).
  - Detect Windows system light/dark preference via `advapi32.dll` (`RegGetValueW` on `HKCU\Software\Microsoft\Windows\CurrentVersion\Themes\Personalize\AppsUseLightTheme`) and react to `WM_SETTINGCHANGE`.
- **IME composition** (`Floria.Win32.Imm32`):
  - Handle `WM_IME_STARTCOMPOSITION`, `WM_IME_COMPOSITION` (`GCS_RESULTSTR` / `GCS_COMPSTR`), and `WM_IME_ENDCOMPOSITION`, positioning the candidate window near the focused text widget caret (`ImmSetCandidateWindow` / `ImmSetCompositionWindow`).
- **Popups, menus, and drag-and-drop** (`Floria.Win32.Shell`):
  - Implement popup windows with `WS_POPUP` + `WS_EX_TOOLWINDOW` + `WS_EX_NOACTIVATE` and dismiss on outside click or deactivation (`WM_CAPTURECHANGED`, `WM_ACTIVATE`, `WM_CANCELMODE`).
  - Support file drops into windows via `DragAcceptFiles` / `WM_DROPFILES` / `DragQueryFileW`, bridged to `DoDropData` (`text/uri-list`).
- **Floria custom file dialog and theme paths**:
  - Update [`floria.toolkit.dialogs.pas`](../toolkit/src/main/pascal/floria.toolkit.dialogs.pas) and [`floria.toolkit.theme.pas`](../toolkit/src/main/pascal/floria.toolkit.theme.pas) to use `USERPROFILE` fallback when `HOME` is unset, `PathDelim` for path joining, and `GetLogicalDrives` in the file dialog sidebar/root navigation instead of `/proc/mounts` and hardcoded `'/'`.
- **Exit Gate**: Interactive verification inside a QEMU/KVM Windows 10/11 VM confirms HiDPI scaling, dark/light theme detection, CJK IME typing, `extendedClientArea` window dragging/snapping, popup dismissal, clipboard copy/paste, file drag-and-drop, and Floria file dialog drive browsing.

---

### Phase 5: Hardware GPU Presentation on Windows (`WGL`)

**Goal**: Provide optional hardware-accelerated OpenGL presentation on Windows reusing `TFtCanvasGL` and the existing shader batcher, while retaining CPU GDI as automatic fallback.

- **WGL context loader** (`Floria.GL` + `Floria.Toolkit.Backend.WGL`):
  - Dynamically load `opengl32.dll` (`wglCreateContext`, `wglDeleteContext`, `wglMakeCurrent`, `wglGetProcAddress`) and `gdi32.dll` (`ChoosePixelFormat`, `SetPixelFormat`, `SwapBuffers`).
  - Create a core/compatibility GL context via `wglCreateContextAttribsARB` when available, configure VSync via `wglSwapIntervalEXT`, and wire `TFtCanvasGL` + texture-quad presentation matching `TFtEGLWindow`'s `FLORIA_BACKEND=cpu` fallback semantics.
- **Exit Gate**: GPU-accelerated windows render tear-free on a real Windows desktop/VM with `FT_EGL_ENABLED` / `FLORIA_BACKEND=gpu`, and fall back silently to GDI presentation under Wine or software-only adapters lacking GL 2.1+/3.x.

---

### Phase 6: CI Automation, PasBuild Registry, and Release Packaging

**Goal**: Automate Windows regression testing and produce reproducible Windows release archives from the Linux release pipeline.

- **GitHub Actions**:
  - Add a `windows-latest` job in `.github/workflows/ci.yml` installing Blaise + PasBuild and running the Windows module test suites natively on GitHub's Windows runner.
- **Release tooling and registry**:
  - Extend `kirana-distro/scripts/kirana-release.py` to cross-build `*-windows-x86_64.zip` archives for desktop apps (`blaise-updater`, etc.) using `blaise --target windows-x86_64` and include `floria-win32` in PasBuild registry manifest generation (`graemeg/pasbuild-registry`).
- **Repository invariants and docs**:
  - Update [`scripts/check-repo.py`](../scripts/check-repo.py), [`docs/toolkit.md`](toolkit.md), [`docs/testing.md`](testing.md), and [`README.md`](../README.md) with Windows build, Wine test, and VM test instructions.
- **Exit Gate**: Both Linux and `windows-latest` CI jobs pass on `main`, `scripts/check-repo.py` exits `0`, and `kirana-release.py` produces verified Linux and Windows release archives.

---

## Implementation Status Summary

| Phase | Scope | Verification |
|---|---|---|
| Phase 1 | `Floria.DynLib` Windows LLP64/kernel32 bindings, `bench.suites` QPC timer, `<profile id="windows">`, `scripts/windows-test.sh`, `floriajs` Windows absolute path resolution | Verified on `windows-x86_64` under `wine-11.0` and native Linux |
| Phase 2 | `%WINDIR%\Fonts` + user font discovery, Windows family/emoji mapping, `libharfbuzz-0.dll` optional probe, Windows drive-letter cache key fix | `floria-text` suite passes on both Wine and Linux |
| Phase 3 | Dedicated `win32/` (`floria-win32`) module, `Floria.Toolkit.Backend` compile-time dispatcher, `Floria.Toolkit.Backend.Win32` (`TFtWin32Window` + GDI `StretchDIBits` + Win32 event loop + clipboard + cursors) | `floria-win32`, `floria-toolkit`, and `floria-ftml` suites pass on both Wine and Linux |
| Phase 4 | `Floria.Win32.Dwm` (dark titlebar, Win11 corners, extended frame, Per-Monitor DPI v2), `Floria.Win32.Imm32` (CJK/IME), `Floria.Win32.Shell` (`WM_DROPFILES`, Windows dark-mode registry, logical drives), Floria file dialog + theme Windows path parity | Automated unit tests pass on Wine and Linux; interactive visual checks available via `scripts/windows-test.sh vm` |
| Phase 5 | `Floria.GL` `opengl32.dll` + `wglGetProcAddress` loader, `Floria.Win32.Wgl`, `Floria.Toolkit.Backend.WGL` (`TFtWGLWindow` with automatic CPU GDI fallback) | `floria-gpu` and `TFtWGLWindow` tests pass under Wine |
| Phase 6 | `.github/workflows/ci.yml` Windows job, `scripts/ci.sh` optional Wine run, `kirana-release.py` Windows zip packaging + `floria-win32` registry auto-discovery, documentation updates | Verified via `scripts/check-repo.py`, Linux reactor build, and full Wine test suite |

### Implementation Notes

- **Win64 external ABI across cached units**: In `Floria.Win32.Kernel32`, `Floria.Win32.User32`, and `Floria.Win32.Gdi32`, all `cdecl; external` DLL declarations are placed in the `implementation` section behind Pascal wrapper functions in `interface`. Keeping the `external` call site in the same unit ensures Win64 ABI register lowering (`%rcx`, `%rdx`, `%r8`, `%r9` plus 32-byte shadow space) even when downstream units import from cached `.o` interfaces.
- **Win64 `HKEY_CURRENT_USER` sign extension**: On x86_64 Windows, predefined registry keys such as `HKEY_CURRENT_USER` are 32-bit values sign-extended to 64 bits (`Pointer(Int64(Int32($80000001)))`).
