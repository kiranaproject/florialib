# florialib — Project Rules

## Build & Installation Workflow

Whenever any source file in `<module>/src/main/pascal/` (or `toolkit/src/main/resources/`) is added, modified, or refactored:

1. **Verify manifests and docs**: `python3 scripts/check-repo.py`
2. **Install to local repository and test**: Run `./build.sh install` followed by `DISPLAY=:0 ./build.sh test`. For single-module iteration, use `pasbuild install -m <module> --compiler ~/.local/bin/blaise` and `DISPLAY=:0 pasbuild test -m <module> --compiler ~/.local/bin/blaise`.
3. **Benchmarks**: Run `./build.sh bench --suite all` (or `--suite css|layout|ftml|canvas|text|gpu|path`) when tuning performance-critical paths.

`toolkit/project.xml` retains an empty `pic` profile stub for compatibility with older CLI invocations; Blaise builds `florialib` modules directly without separate `-Cg` flags.

## Dependencies

- **Zero external Pascal package dependencies for core/toolkit**: Core modules (`core` through `toolkit`) have no external Pasbuild package dependencies (`fpgui-framework` is not used; `ftpas` is retired). Optional `ftml` (`floria-ftml`) depends on `floriajs`. All CPU vector rasterization (`Floria.Raster.*`, `Floria.Canvas.CPU`), font parsing/rasterization (`Floria.Font.SFNT`, `.CFF`, `.Raster`, `.Engine`; no FreeType dependency), X11 protocol/WM/compositor layers (`Floria.X11.*`; no `libxcb` dependency), and dynamic runtime bindings (`Floria.Text.HarfBuzz`, `Floria.GL`, `Floria.EGL`) are first-party Object Pascal.

## Pasbuild Configuration File

- **`project.xml`** is the only project descriptor configuration file used by Pasbuild.
- **`pasbuild.json` does not exist**. Never look for, reference, create, or expect `pasbuild.json`. Always read, inspect, and configure `project.xml`.

## Tool Call Schema Invariants

- **`find_by_name` Requires `Pattern`**: When invoking `find_by_name`, always provide `Pattern` (for example `Pattern: "*"` when listing directory contents).
- **Required Metadata**: Supply all required metadata fields (`toolSummary`, `toolAction` where supported by the active tool schema).

## Canvas & Compositor Geometry Invariants

- **Symmetric Shadow Expansion**:
  - In `TFloriaCanvasCPU.DrawShadow`, expansion must remain mathematically symmetric on all 4 boundaries:
    `X + OffsetX - Expand * 0.5, Y + OffsetY - Expand * 0.5, W + Expand, H + Expand`
    with concentric corner radius `CurR := Radius + (Expand * 0.5)`. Never apply hardcoded vertical expansion biases.
- **X11 Input-Only Window Stacking**:
  - In `floria.x11.wm.pas`, outer resize margins over background windows are managed via an `InputOnly` window (`ResizeWindow`) parented to root and stacked immediately below `FrameWindow` (`X11_STACK_BELOW`).

## Linux Windowing & Display Server Policy

- **Strictly X11 Only (No Wayland)**:
  - All Linux windowing, window management protocols (`floria.x11.wm`), compositor integration (`floria.x11.wm.compositor`), and EGL (`DRI3` + `Present` + `GBM`) presentation target native **X11** (`floria-x11`, zero `libxcb`).
  - **Never reference, propose, design for, or insert Wayland** into code, configuration, architectural documentation, roadmaps, or README files.
  - All display and imaging engineering effort is dedicated to vector graphics fidelity (`Floria.Raster.*`, `Floria.Canvas.*`), color pipelines, typography, and EGL/GL presentation on X11.


