# florialib — Project Rules

## Build & Installation Workflow

Whenever any source file in `src/main/pascal/` is added, modified, or refactored:

1. **Run tests**: `pasbuild test -p pic` (all tests must pass with `E:0 F:0`).
2. **Install to local repository**: **Always** run `pasbuild install -p pic` immediately after successful testing. This step publishes the compiled units (`.ppu`, `.o`) to the local package repository (`~/.pasbuild/repository/florialib/`), enabling downstream consumer projects (such as `floria-toolkit` and `wmsama`) to resolve and link against the updated `florialib`.

The `pic` profile adds `-Cg` (Position-Independent Code). It must be used for both testing and installation so downstream shared libraries can link against the installed units.

## Dependencies

- **Zero external Pascal package dependencies**: `florialib` has no Pasbuild package dependencies (`fpgui-framework` is not used). All CPU vector rasterization (`Floria.Raster.*`, `Floria.Canvas.CPU`) and dynamic system FFI bindings (`Floria.Font.FreeType`, `Floria.Text.HarfBuzz`, `Floria.GL`, `Floria.EGL`, `Floria.XCB.*`) are first-party Object Pascal.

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


