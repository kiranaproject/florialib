# florialib — Project Rules

## Build & Installation Workflow

Whenever any source file in `<module>/src/main/pascal/` (or `toolkit/src/main/resources/`) is added, modified, or refactored:

1. **Verify manifests and docs**: `python3 scripts/check-repo.py`
2. **Install to local repository and test**: **Always** run `./build.sh install` followed by `./build.sh test` (all tests must pass with `E:0 F:0`). If an interface changes in `toolkit`, run `./build.sh clean` beforehand if incremental `.bif`/`.o` files conflict.

The `pic` profile adds `-Cg` (Position-Independent Code). It is enabled by default for reactor builds so downstream shared libraries (`libft.so` in `floria-toolkit`) can link against the installed modules.

## Dependencies

- **Zero external Pascal package dependencies for core/toolkit**: Core modules (`bindings`, `core` through `toolkit`) have no external Pasbuild package dependencies (`fpgui-framework` is not used; `ftpas` is retired). Optional `ftml` (`floria-ftml`) depends on `floriajs`. All CPU vector rasterization (`Floria.Raster.*`, `Floria.Canvas.CPU`) and dynamic system FFI bindings (`Floria.Font.FreeType`, `Floria.Text.HarfBuzz`, `Floria.GL`, `Floria.EGL`, `xcb*`, `x11_keysymdef`) are first-party Object Pascal or bindings.

## Pasbuild Configuration File

- **`project.xml`** is the only project descriptor configuration file used by Pasbuild.
- **`pasbuild.json` does not exist**. Never look for, reference, create, or expect `pasbuild.json`. Always read, inspect, and configure `project.xml`.

## Tool Call Schema Invariants

- **`find_by_name` Requires `Pattern`**: In `find_by_name`, the `Pattern` property is strictly required by the tool validator schema (`required: ["SearchDirectory", "Pattern", "toolSummary", "toolAction"]`). Never omit `Pattern`, even when specifying `Extensions` or `Type`. When searching by extension or listing directory contents, always explicitly set `Pattern: "*"`.
- **Required Metadata**: Every tool call must include both `toolSummary` (2–5 word noun phrase) and `toolAction` (2–5 word verb phrase).

## Canvas & Compositor Geometry Invariants

- **Symmetric Shadow Expansion**:
  - In `TFloriaCanvasCPU.DrawShadow`, expansion must remain mathematically symmetric on all 4 boundaries:
    `X + OffsetX - Expand * 0.5, Y + OffsetY - Expand * 0.5, W + Expand, H + Expand`
    with concentric corner radius `CurR := Radius + (Expand * 0.5)`. Never apply hardcoded vertical expansion biases.
- **X11 Input-Only Window Stacking**:
  - In `floria.xcb.wm.pas`, outer resize margins over background windows are managed via an `InputOnly` window (`ResizeWindow`) parented to root and stacked immediately below `FrameWindow` (`XCB_STACK_MODE_BELOW`).

## Linux Windowing & Display Server Policy

- **Strictly X11/XCB Only (No Wayland)**:
  - All Linux windowing, window management protocols (`floria.xcb.wm`), compositor integration (`floria.xcb.wm.compositor`), and EGL presentation target native **X11/XCB** (`libxcb`).
  - **Never reference, propose, design for, or insert Wayland** into code, configuration, architectural documentation, roadmaps, or README files.
  - All display and imaging engineering effort is dedicated to vector graphics fidelity (`Floria.Raster.*`, `Floria.Canvas.*`), color pipelines, typography, and EGL/GL presentation on X11.


