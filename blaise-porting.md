# Porting florialib to the Blaise Compiler

> [!NOTE]
> Status: Historical porting record (completed on branch `port/blaise`, merged to `main`).
> Subsequent changes split XCB bindings into `bindings/` (`floria-bindings`),
> removed the `florialib` umbrella module, renamed module directories to flat
> Blaise conventions, consolidated `floria-toolkit` and `floria-ftml` inside the
> reactor (`0.3.1-SNAPSHOT`), and added `tools/bench/`. See [README.md](README.md)
> and [docs/architecture.md](docs/architecture.md) for current repository layout
> and build commands.

This document records the result of porting `florialib`, `floria-toolkit`,
`floria-ftml`, the `florialib` umbrella module, `tools/ftml-embed`,
`build.sh`, and `scripts/check-repo.py` from Free Pascal to the Blaise
Compiler on branch `port/blaise`.

The port is functionally complete: all module test suites pass.

## Build and test environment

- **Branch**: `port/blaise`
- **Compiler**: `~/.local/bin/blaise` (0.17.0-SNAPSHOT)
- **Build tool**: `pasbuild`
- **X11 display**: `DISPLAY=:0`
- **Shared library path**: `/home/afumi/.local/usr/lib/x86_64-linux-gnu`
  holds the unversioned development symlinks for the XCB extensions
  (`libxcb-icccm.so`, `libxcb-ewmh.so`, etc.). Blaise resolves `DT_SONAME`
  through `LIBRARY_PATH` when linking XCB and X11 targets.

```bash
export BLAISE_RTL_SRC=/home/afumi/blaise/files/compiler/src/main/pascal
export LIBRARY_PATH=/home/afumi/.local/usr/lib/x86_64-linux-gnu${LIBRARY_PATH:+:$LIBRARY_PATH}
export DISPLAY=:0
```

`BLAISE_RTL_SRC` is required in this environment: the prebuilt RTL `.o`
files beside the compiler carry a different build id from the compiler
binary, so a fresh compile otherwise reports `iface compiled by a different
blaise binary` and falls back to a degraded unit. If `target/units` still
contains interfaces from an older run, remove `target/units` and
`target/test-units` before rebuilding.

## Result

Modules in dependency order from `project.xml`:

| Module | Result |
|---|---|
| `floria-core` | Ported; `OK (77 tests)`; added `Floria.DynLib` in `floria-core/src/main/pascal/floria.dynlib.pas` |
| `floria-path` | Ported; `OK (67 tests)` |
| `floria-image` | Ported; `OK (26 tests)` |
| `floria-dom` | Ported; `OK (258 tests)` |
| `floria-text` | Ported; `OK (30 tests)` |
| `floria-canvas` | Ported; `OK (119 tests)` |
| `floria-svg` | Ported; `OK (37 tests)` |
| `floria-gpu` | Ported; `OK (38 tests)` |
| `floria-xcb` | Ported; `OK (77 tests)` |
| `floria-toolkit` | Ported; `OK (157 tests)` |
| `floria-ftml` | Ported; `OK (24 tests)` |
| `florialib` umbrella | Ported; `pasbuild test -m florialib` succeeds |
| `tools/ftml-embed` | Ported; builds with Blaise and emits compilable resource units |
| `build.sh` | Rewritten as a Blaise-only build script; `res`, `tools`, `compile`, `test`, `install`, `clean` targets |
| `scripts/check-repo.py` | Passes: `139 library units` |

### Verification performed

```bash
# floria-toolkit
pasbuild test -m floria-toolkit --compiler ~/.local/bin/blaise
# -> OK (157 tests)

# floria-ftml
pasbuild test -m floria-ftml --compiler ~/.local/bin/blaise
# -> OK (24 tests)

# umbrella module
pasbuild test -m florialib --compiler ~/.local/bin/blaise
# -> BUILD SUCCESS

# install and tool
pasbuild install --compiler ~/.local/bin/blaise
(cd tools/ftml-embed && pasbuild compile --compiler ~/.local/bin/blaise)
# -> bin/ftml_embed

# repository consistency
python3 scripts/check-repo.py
# -> Repository checks passed (139 library units)

# build.sh smoke tests
./build.sh res
./build.sh tools
```

`git status` contains no build artifacts (`target/`, `bin/`, `.ide/` are
ignored).

## Porting decisions and problems resolved

The following non-obvious changes were required. They are grouped by the
compiler or runtime behaviour that forced them.

### 1. Constructor overloads across the widget hierarchy

Blaise rejects a class that declares `constructor Create` as an override
while the base also declares other `Create` overloads, and
`inherited Create(...)` always resolves to the first declared base overload.
Secondary constructors were therefore renamed to distinct names:

`CreateBounds`, `CreateBoundsWithCaption`, `CreateBoundsWithGroup`,
`CreateBoundsWithDirection`, `CreateBoundsWithFile`, `CreateBoundsWithKind`,
`CreateBoundsWithOrientation`, `CreateBoundsWithPath`, `CreateBoundsWithText`,
`CreateBoundsWithUrl`, `CreateWithDirection`, `CreateWithFile`,
`CreateWithGroup`, `CreateWithOrientation`, `CreateWithPath`,
`CreateWithText`, `CreateWithUrl`, `CreateAnchored`, `CreateKind`.

Classes that previously relied on a virtual `Create(AParent)` dispatching to
a defaulted overload now declare an explicit plain `Create(AParent)` that
forwards to the named constructor.

### 2. Virtual window constructors became a factory

`TFtCustomWindow.Create(W, H, Title)` is no longer virtual.
`FtRegisterWindowFactory` / `TFtWindowFactory` replaces
`TFtCustomWindowClass` / `GDefaultWindowClass`. The X11 and EGL backends
register `FtCreateX11BackendWindow` and `FtCreateEGLWindow`.

Reason: a virtual constructor in a descendant of a class with reintroduced
constructors made the compiler emit an empty VMT slot (`.quad` with no
operand), which the assembler rejects. `TFtFTMLWindow` uses `reintroduce`;
`TFtFTMLForm` initialises its design in `AfterConstruction`.

### 3. `TFtCamera2D` is a class, not a record

A stale exported interface for the record type lost its methods during a
separate test compilation, producing `Class 'TFtCamera2D' has no method
'WorldToScreen'`. Converting it to a class and removing `PFtCamera2D`
removed the ambiguity.

### 4. Unit-level weak references retain anyway

`[Weak]` / `[Unretained]` on a unit-level variable does not stop ARC from
retaining. `GGrabbedPopupWindow` is stored as an implementation `Pointer`
and exposed through `GGrabbedPopupWindow()` /
`SetGGrabbedPopupWindow()`. `GActiveWindow` remains a strong registry;
teardown that releases the last owner calls `FtSetActiveWindow(nil)` first.

### 5. Signal bridges must be owned

`TFtFTMLHost.FBridges` is `TList<TFtFTMLSignalBridge>` (owning) and
`TFtFTMLSignalBridge.FHost` is `[Weak]`. With the original
`TList<Pointer>`, bridges were freed immediately after `AttachSignals`,
leaving widget event properties pointing at released memory. This caused
crashes during `Evaluate()` → `SetValue()` → `OnChange`.

### 6. Large dispatch chains crash the native code generator

The 41-branch `else if AItem.TypeName = ...` chain in
`TFtFTMLHost.BuildWidgetTree` overflowed native codegen recursion.
It is now a flat dispatch: `ClassifyItemType()` returns an integer and the
body is a sequence of independent `if code = N then` blocks.

`TFtTable.AddRow([])` also crashed the assembler; the empty array literal
was replaced with an explicit empty dynamic array.

### 7. EGL shader sources must be plain string constants

`glShaderSource` needs a NUL-terminated C string. Typed `PChar` constants
produced garbage under Blaise. `VERTEX_SRC` and `FRAGMENT_SRC` are string
constants passed through local `PChar` variables.

### 8. `ftml-embed` is a tool, not a library unit

`floria.toolkit.ftml.embed.pas` moved from `floria-ftml/src/main/pascal` to
`tools/ftml-embed/src/main/pascal`. It is build-time code. Building it in the
same bootstrap as `Floria.Toolkit.FTML` triggered a compiler codegen fault.

The generated unit now targets Blaise and calls
`RegisterFTMLResource(..., @Array[0], Size)` with a `Pointer` data parameter.
`EmitRes` / binary `.res` output was removed; `--res` reports that resource
unit emission is required.

The registry copies incoming bytes with `GetMem`/`Move`, so generated static
arrays and caller-owned buffers both have a safe lifetime.

### 9. ARC, `.Free()`, and ownership

`Free()` still exists and releases the reference held by its variable, but
it does **not** force destruction while another owner still references the
object. That distinction caused two real bugs during the port:

- `TFtFTMLHost.HandleEngineItemRemoving` called `targetW.Free()` while the
  widget was still in `parentW.Children`. The parent list kept it alive, so
  removed rows stayed mounted and a Repeater rebuild appended duplicates.
  The fix is to delete the widget from `parentW.Children` first, clear
  `targetW.Parent`, and then release the reference.
- Bridges were removed from the owning `FBridges` list and collected in a
  raw `TList<Pointer>` for a later `.Free()`. Deleting from `FBridges` had
  already released them, leaving dangling raw pointers. The fix is to let
  the owning list release the bridges and never free them a second time.

Other ownership changes:

- Objects still strongly referenced elsewhere are released with `:= nil`
  rather than `Free()`, so it is obvious that the owning collection or
  field decides the lifetime.
- `TFtMessageDialog.Destroy` unhooks `OnResize` / `OnWindowKey` and hides
  its window before releasing it.
- Non-owning widget/window registries use `TList<Pointer>` and clear
  child-to-parent back-references during teardown.
- `[Weak]` works on object fields (`TFtFTMLSignalBridge.FHost`), not on
  unit-level variables. The `[Weak]` annotations on `GActiveWindow`,
  `GGrabbedPopup`, and `GModalWindow` were removed because they were
  ignored; the popup grab owner uses an explicit pointer-backed accessor.

### 10. Blaise/Pascal stdlib differences encountered

- Strings are 0-based, byte-indexed. `S[i]` is a `Byte`.
  `Pos` is 0-based and returns `-1` when absent.
- `Char`, `AnsiChar`, `WideChar`, `WideString`, `RawByteString`,
  `TextFile`, `TSearchRec`, `TFPList`, `TStringList.DelimitedText`,
  `TFormatSettings`, `StrToFloatDef`, `RoundTo`, `FormatFloat`,
  `SetExceptionMask`, `TNotifyEvent`, and `ClassName` do not exist.
- `TList<T>` has no `Remove` or `Move`; use `IndexOf` + `Delete`, and
  `Delete` + `Insert`.
- `GetMem` / `ReallocMem` return the new pointer.
- Pointer subscripting is not supported; use `(P + Index)^`.
- `PChar` supports no pointer arithmetic or `^` dereference; cast through
  `PByte` for byte access.
- `Move` does not accept a string element as destination; use
  `PByte(PChar(S))^`.
- `TStringList.Text` was unsafe in this compiler build; line buffers were
  converted to `TList<string>` with `SplitLines` / manual joins.
- `SetString`, `Val`, `MkDir`, `FindFirst`/`FindNext`/`FindClose`, and
  `IniFiles` were replaced with `Copy`, `StrToIntDef`, `ForceDirectories`,
  `IO.Files.ListDirectory`, and manual line parsing.
- `AssertNotNull` takes `TObject`; pointer assertions use
  `AssertTrue(..., Ptr <> nil)`.
- `AssertEquals` has no 3-argument float overload; tests pass an explicit
  `0.0` delta.
- Test runners use `blaise.testing`, `blaise.testing.runner.text`, and
  `Halt(RunAll())`.

### 11. Stdlib replacements used

- `IniFiles` / `TIniFile` → manual line parsing over text read by
  `FtReadTextFile` (`Floria.Toolkit.Types`).
- `FindFirst` / `TSearchRec` → `IO.Files.ListDirectory`, `TDirEntry`,
  `TFileKind`.
- `TFileStream` / `TStringStream` → `TFileInputStream` /
  `TFileOutputStream` or `FtReadTextFile` / `FtWriteTextFile`.
- `TStringList.DelimitedText` → `StrUtils.SplitChar`, which returns
  `TList<string>`.
- `GetTickCount64` → exported from `Floria.Toolkit.Types`
  (`DateUtils.InstantNow`).
- `fpcres` / `{$R ...}` → `scripts/generate-toolkit-resources.py`, which
  generates `Floria.Toolkit.Icons.Data` and `Floria.Toolkit.Theme.Data`.

## Resolved lifetime problem (Repeater removal)

The last failing test was `floria-ftml`
`TestFTMLDynamicLoaderRepeaterAndCreateObject`. After `fruits.remove(0)` the
VBox showed seven labels (`HDR, Apple, Banana, Cherry, Banana, Cherry, FTR`)
instead of four. The JS Repeater rebuild path was correct; the host removal
callback was not. `targetW.Free()` did not remove the widget from
`parentW.Children`, so the old widgets stayed alive and the rebuilt rows
were added on top. Deleting the widget from the parent list before releasing
it fixed the test. The same change also removed the raw-pointer bridge
cleanup that could double-free bridges.

## Verification sequence for a clean checkout

```bash
cd /home/afumi/Documents/projects/kirana/florialib
export BLAISE_RTL_SRC=/home/afumi/blaise/files/compiler/src/main/pascal
export LIBRARY_PATH=/home/afumi/.local/usr/lib/x86_64-linux-gnu${LIBRARY_PATH:+:$LIBRARY_PATH}
export DISPLAY=:0

python3 scripts/generate-toolkit-resources.py
pasbuild test --compiler ~/.local/bin/blaise
pasbuild install --compiler ~/.local/bin/blaise
(cd tools/ftml-embed && pasbuild compile --compiler ~/.local/bin/blaise)
python3 scripts/check-repo.py

./build.sh res
./build.sh tools
git status
```

`tools/ftml-embed` depends on repository artifacts, so run
`pasbuild install` before building it from scratch. Every module test suite
passes.
