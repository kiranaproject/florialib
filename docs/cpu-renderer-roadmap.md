# First-Party CPU Rasterizer and AggPas Removal Roadmap

> [!NOTE]
> Status: Completed. `fpgui-framework` and all `agg_*` imports have been removed
> across `florialib` and consolidated modules, replaced by `Floria.Raster.*`,
> the pure Object Pascal font engine (`Floria.Font.*`), `Floria.Canvas.CPU`,
> and `Floria.DynLib`. The dynamic `libfreetype` binding used during the
> initial cut-over has since been replaced by first-party sfnt/CFF/rasterizer
> units. These invariants are enforced by `scripts/check-repo.py`.

This specification records the engineering plan that replaced the `fpgui-framework` (`extras/aggpas`) dependency in `florialib` and `floria-toolkit` with first-party pure Object Pascal CPU rendering units (`Floria.Raster.*`, the pure font engine, and `Floria.Canvas.CPU`).

---

## Current Dependency Surface

At present, `florialib` depends on a single external Pascal package in `project.xml`: `fpgui-framework` (`2.2.0-SNAPSHOT`), used exclusively for its bundled AggPas sources (`agg_*`). While higher-level geometry (`Floria.Path.Engine*`), blend math (`Floria.Canvas.Blend`), color management (`Floria.ColorSpace`), filter graphs (`Floria.Canvas.Filter`), display lists (`Floria.DisplayList*`), and GPU pipelines (`Floria.GPU.*`, `Floria.Canvas.GL`) are already first-party Pascal, CPU rasterization and FreeType FFI still pass through `agg_*` units.

### Codebase Inventory

| Layer / File | AggPas / fpGUI Usage | Replacement Target |
|---|---|---|
| `florialib/project.xml`, `floria-toolkit/project.xml` | `<dependency><name>fpgui-framework</name><version>2.2.0-SNAPSHOT</version></dependency>` | Remove dependency in Phase 4.6 after dual-backend cutover |
| `Floria.Image.Core` | `agg_basics`, `agg_rendering_buffer`, `agg_pixfmt`, `agg_pixfmt_rgba` | Native row-stride surface view (`TFloriaRasterBuffer`) |
| `Floria.Canvas.Blend` | `agg_basics`, `agg_pixfmt`, `agg_color` (`FloriaAggBlendAdaptor`) | Direct BGRA32/coverage span blender operating on `TBgraPixel` buffers |
| `Floria.Font` | `agg_gamma_functions`, `agg_font_freetype`, `agg_font_cache_manager` | `Floria.Font.FreeType` + first-party `TFloriaGlyphCache` with gamma LUT |
| `Floria.Text.Emoji` | `agg_basics`, `agg_font_freetype_lib` (`FT_Select_Size`, `FT_LOAD_COLOR`) | `Floria.Font.FreeType` dynamic bindings |
| `Floria.Path.Ops` (+ `floria.path.ops.test.pas`) | `agg_basics`, `agg_path_storage`, `agg_conv_curve` (`ExportToAggPath`, `ToAggPath`, `FromAggPath`, Agg bool overloads) | Remove `agg_*` interop methods and overloads once consumers cut over |
| `Floria.Canvas.Agg` | 23 `agg_*` units (`rasterizer_scanline_aa`, `scanline_u`, `conv_stroke`, `conv_curve`, `span_gradient`, `gradient_lut`, `gsv_text`, etc.) | `Floria.Canvas.CPU` (`TFloriaCanvasCPU`) backed by `Floria.Raster.*` |
| `Floria.SVG.Rasterizer` | 14 `agg_*` units + `TFloriaCanvasAgg` parameter type | `TFloriaCanvasCPU` / `TFloriaCanvas` + `Floria.Raster.Path` / `TFloriaPath` |
| `Floria.Text.Paragraph` | 7 `agg_*` units + `Floria.Canvas.Agg` | `TFloriaCanvasCPU` + `TFloriaFont` / `TFloriaGlyphCache` |
| `Floria.DisplayList`, `Floria.DisplayList.Spatial` | `agg_basics`, `agg_color`, `agg_trans_affine`, `agg_path_storage`, `Floria.Canvas.Agg` | `Floria.Canvas.CPU` + `Floria.Geometry` / `Floria.Raster.Path` |
| `Floria.GPU.Atlas` | `Floria.Canvas.Agg`, `agg_path_storage` (fallback blob rasterizer) | `TFloriaCanvasCPU` (`TSVGPathData` / `TFloriaPath` rasterization) |
| `floria-toolkit` (`ft.canvas.pas`, `ft.window.pas`, `ft.backend.*`, `ft.widget*`, `ft.theme.pas`, `ft.dialogs.pas`) | Zero direct `agg_*` imports; references `Floria.Canvas.Agg` (`TFloriaCanvasAgg` / `TFtCanvasAgg`) | Rename aliases and instantiate `TFloriaCanvasCPU` (`TFtCanvasCPU`) |
| `tools/pathbench`, `tools/pathgolden`, `scripts/check-repo.py`, docs | `-Fu.../fpgui-framework/...` paths and `fpgui-framework` guard checks | Native `florialib` units only; flip `check-repo.py` to forbid `agg_*` and `fpgui-framework` |

---

## Target Architecture

All CPU rendering lives under first-party dotted namespaces in `florialib` alongside the existing abstract `TFloriaCanvas` (`Floria.Canvas`) and GPU backend (`Floria.Canvas.GL`):

```
                    ┌───────────────────────────────────┐
                    │      Floria.Canvas (Abstract)     │
                    │           TFloriaCanvas           │
                    └─────────┬───────────────┬─────────┘
                              │               │
               ┌──────────────▼───┐       ┌───▼──────────────┐
               │ Floria.Canvas.CPU│       │ Floria.Canvas.GL │
               │ TFloriaCanvasCPU │       │ TFloriaCanvasGL  │
               └──┬───────┬───┬───┘       └──────────────────┘
                  │       │   │
     ┌────────────▼──┐  ┌─▼───▼──────────┐  ┌─────────────────────────┐
     │Floria.Raster.*│  │Floria.Canvas.  │  │  Floria.Font.FreeType   │
     │Cells, Scanline│  │Blend &         │  │  dynlibs libfreetype.6  │
     │Stroke, Span,  │  │Floria.Image.   │  │  + TFloriaGlyphCache    │
     │Gradient, Path │  │Core            │  │                         │
     └───────────────┘  └────────────────┘  └─────────────────────────┘
```

### Design Choices

1. **Clean Native Naming**: New backend resides in `Floria.Canvas.CPU` (`TFloriaCanvasCPU = class(TFloriaCanvas)`), supported by modular internal raster units (`Floria.Raster.*`) and `Floria.Font.FreeType`. Downstream `floria-toolkit` migrates cleanly from `*Agg` identifiers (`TFtCanvasAgg`) to `TFtCanvasCPU`.
2. **256-Level Analytic AA Scanline Cell Rasterizer**: `Floria.Raster.*` implements 24.8 fixed-point subpixel edge coverage (`TFloriaRasterCell` accumulation sorted by `(Y, X)`), nonzero and even-odd winding accumulation, gamma LUT mapping, and unpacked 8-bit coverage horizontal span emission. This preserves sub-pixel fidelity and pixel determinism tested by `tools/pathgolden`.
3. **Pure Font Engine**: `Floria.Font.SFNT`, `Floria.Font.CFF`, `Floria.Font.Raster`, and `Floria.Font.Engine` parse TrueType/CFF outlines, cmap metrics, kerning, and CBDT/CBLC color bitmaps and rasterize glyphs with a 24.8 fixed-point cell accumulator, without `agg_font_*` or `libfreetype`.
4. **Dedicated Direct Path Stroker (`Floria.Raster.Stroke`)**: Stroking uses fast direct polyline contour expansion supporting Miter, Bevel, and Round joins plus Butt, Square, and Round caps, avoiding polygon boolean self-union overhead on routine strokes while keeping `Floria.Path.Engine.Offset` for explicit geometric inflation and boolean modeling.
5. **Dual-Backend Parallel Migration**: `Floria.Canvas.Agg` remains compilable and tested alongside `Floria.Canvas.CPU` until A/B pixel diff golden tests verify parity, downstream consumers cut over cleanly, and AggPas is deleted in one controlled final phase.

---

## Phased Engineering Breakdown

### Phase 4.1: Buffer and Blender Decoupling

**Goal**: Remove `agg_*` imports from pixel storage and blending foundations without breaking `Floria.Canvas.Agg`.

- **`Floria.Image.Core`**: Replace `agg_basics`, `agg_rendering_buffer`, `agg_pixfmt`, and `agg_pixfmt_rgba` with a native stride/pointer surface view record (`TFloriaRasterBuffer`) wrapping either a `TFloriaImage` or an external `Pointer` (`BGRA32`).
- **`Floria.Canvas.Blend`**: Remove `agg_basics`, `agg_pixfmt`, `agg_color` and relocate `FloriaAggBlendAdaptor` into `Floria.Canvas.Agg` (or a temporary internal bridge) during the dual-backend window. Provide pure span/pixel compositing entry points consumed directly by `Floria.Raster.Scanline` and `Floria.Canvas.CPU`.
- **Exit Gate**: `Floria.Image.Core` and `Floria.Canvas.Blend` compile with zero `agg_*` units in their `uses` clauses; all existing blend, color space, blur, and image unit tests pass unchanged.

### Phase 4.2: Core Analytic Scanline Rasterizer (`Floria.Raster.*`)

**Goal**: Implement deterministic pure Object Pascal scanline rasterization, curve flattening, direct stroking, and gradient/image span generation.

| Unit | Responsibility |
|---|---|
| `Floria.Raster.Types` | 24.8 fixed-point subpixel primitives, fill rules (`frNonZero`, `frEvenOdd`), join/cap enums, gamma LUT tables, and raster clip box types. |
| `Floria.Raster.Path` | Lightweight vertex/command buffer (`MoveTo`, `LineTo`, `Curve3`, `Curve4`, `Close`), affine transform application, adaptive de Casteljau Bezier curve flattening, rounded rect / ellipse generators, and `TFloriaPath` / `TSVGPathData` adapters. |
| `Floria.Raster.Stroke` | Direct open/closed polyline stroke generator (`Width`, `MiterLimit`, Miter/Bevel/Round joins, Butt/Square/Round caps) emitting polygon rings directly to the cell rasterizer without clipper boolean overhead. |
| `Floria.Raster.Cells` | Subpixel line-segment DDA (`Line(X1, Y1, X2, Y2)` in 24.8 fixed point), cell allocation (`X, Y, Cover, Area`), scanline bucket sorting, and dynamic capacity growth with minimal heap churn. |
| `Floria.Raster.Scanline` | Sweeps sorted scanline cells, resolves nonzero (`abs(Cover)`) and even-odd winding rules to `[0..255]` AA coverage runs, applies optional gamma LUT, and emits solid or interpolated spans to `Floria.Canvas.Blend`. |
| `Floria.Raster.Gradient` | Linear and radial gradient LUT builder (256/1024 premultiplied BGRA entries from arbitrary `TSVGGradientElement` / stop arrays), spread modes (`pad`, `reflect`, `repeat`), and inverse-affine coordinate stepping. |
| `Floria.Raster.Span` | Bilinear sub-pixel image sampler (`TFloriaImage` source with edge clamping / premultiplied BGRA output) and affine span interpolator for transformed bitmaps and patterns. |

- **Exit Gate**: Unit test suite covers horizontal/vertical/subpixel lines, concave & self-intersecting polygons (NonZero & EvenOdd), degenerate zero-area paths, Miter/Bevel/Round stroke joins, linear/radial gradients, and bilinear rotated image blits.

### Phase 4.3: Dynamic FreeType Binding and Glyph Cache (`Floria.Font.FreeType`)

**Goal**: Eliminate `agg_font_freetype_lib`, `agg_font_freetype`, `agg_font_cache_manager`, and `agg_gamma_functions`.

- **`Floria.Font.FreeType`**: Load `libfreetype.so.6` dynamically via `dynlibs` (following `Floria.Text.HarfBuzz` failure-safe loader conventions). Expose required types (`FT_Library`, `FT_Face`, `FT_GlyphSlot`, `FT_Outline`, `FT_Bitmap`, `FT_BBox`, `FT_Matrix`) and functions (`FT_Init_FreeType`, `FT_Done_FreeType`, `FT_New_Face`, `FT_Done_Face`, `FT_Set_Pixel_Sizes`, `FT_Set_Char_Size`, `FT_Select_Size`, `FT_Get_Char_Index`, `FT_Load_Glyph`, `FT_Render_Glyph`, `FT_Get_Kerning`, `FT_Outline_Decompose`).
- **`TFloriaGlyphCache` (integrated with `Floria.Font`)**: Cache keyed by `(FontKey, GlyphIndex / SubpixelBin)` storing 8-bit grayscale coverage bitmaps, bitmap offsets (`Left`, `Top`, `Width`, `Rows`, `Pitch`), advance width, gamma-adjusted coverage table (`FGamPower` replacement), and extracted `Floria.Raster.Path` outlines for rotated/scaled vector glyphs.
- **`Floria.Text.Emoji`**: Replace `agg_basics` and `agg_font_freetype_lib` imports and static external `FT_Select_Size` with `Floria.Font.FreeType` dynamic calls (`FT_LOAD_COLOR` BGRA strikes).
- **Minimal Fallback Vector Glyph Set (if needed)**: Replace `agg_gsv_text` usage inside `DrawText(..., ASize)` when no FreeType font object is provided (either resolve default system font via `TFloriaFontManager` or provide a tiny stroke table for headless FreeType-absent fallback).
- **Exit Gate**: Zero `agg_font_*` or `agg_gamma_*` imports remain in `Floria.Font` and `Floria.Text.Emoji`; HarfBuzz, BiDi, paragraph layout, and Noto Color Emoji tests pass identically.

### Phase 4.4: Native CPU Canvas (`Floria.Canvas.CPU`) and A/B Parity Verification

**Goal**: Implement `TFloriaCanvasCPU = class(TFloriaCanvas)` covering every `TFloriaCanvas` override and verify pixel output against `TFloriaCanvasAgg`.

- **Primitives & State**:
  - `Clear`, `DrawRect`, `DrawRoundedRect`, `DrawRoundedRectOutline`, `DrawCircle`, `DrawCircleOutline`, `DrawLine`, `DrawCheckMark`, `DrawSubMenuArrow`.
  - Clip stacks: `PushClipRect` / `PopClipRect` (`FClipStack`) and anti-aliased `PushClipRoundedRect` / `PopClipRoundedRect` (corner snapshot preserve/restore or analytical mask coverage).
  - Alpha compositing stack (`PushAlpha` / `PopAlpha` / `ResetAlpha`) and all 29 blend modes (`SetBlendMode`).
  - `DrawShadow`, `BlurRect`, `BlurRoundedRect` (calling `Floria.Image.Blur` directly).
  - Images: `DrawImage`, `DrawImageScaled`, `DrawImagePart` (bilinear `Floria.Raster.Span`).
  - Text: FreeType grayscale/outline rendering via `TFloriaGlyphCache` (`DrawText`, `DrawTextCentered`, `DrawTextLeft`, `DrawTextRotated`).
  - Vector paths & SVG: `RenderPath`, `RenderPathGradient`, `DrawSVG`, `DrawSVGScaled`, `DrawSVGFile`, `DrawSVGString`.
- **Dual-Backend Pixel Diff Harness**:
  - Render a golden test corpus across `TFloriaCanvasAgg` and `TFloriaCanvasCPU` (polygons, curves, strokes, joins/caps, gradients, rounded clips, rotated text, UI widget mockups, SVG icons).
  - Assert zero clipping bounds violations, max channel delta within defined sub-pixel AA tolerance (targeting `<= 2/255` on curved boundaries and `0` on axis-aligned primitives), and zero regressions in `tools/pathgolden`.
- **Exit Gate**: Every `TFloriaCanvas` test suite passes on `TFloriaCanvasCPU`; A/B pixel diff suite passes across all golden scenes.

### Phase 4.5: Downstream Consumer Cutover (`florialib` and `floria-toolkit`)

**Goal**: Switch every caller off `Floria.Canvas.Agg` and `path_storage` while keeping builds green at every step.

1. **`Floria.Path.Ops` & `floria.path.ops.test.pas`**: Migrate boolean/offset tests away from `agg_path_storage`; mark or stage `ExportToAggPath` / `ImportFromAggPath` / `ToAggPath` / `FromAggPath` for deletion.
2. **`Floria.SVG.Rasterizer`**: Switch `TFloriaSVGRenderer` signatures from `TFloriaCanvasAgg` to `TFloriaCanvasCPU` (or `TFloriaCanvas` with native SVG path/gradient helpers), emitting vertices directly into `Floria.Raster.Path`.
3. **`Floria.Text.Paragraph`**: Switch embedded canvas reference and underline/strikethrough/highlight stroke rendering from `agg_path_storage` / `agg_conv_stroke` to `Floria.Canvas.CPU` / `Floria.Raster.*`.
4. **`Floria.DisplayList` & `Floria.DisplayList.Spatial`**: Replace `Floria.Canvas.Agg` and `agg_path_storage` / `agg_trans_affine` playback paths with `Floria.Canvas.CPU` and `TFloriaPath` / `TFloriaMatrix2D`.
5. **`Floria.GPU.Atlas`**: Switch fallback complex-path rasterization (`RasterizePath`) from `TFloriaCanvasAgg` / `agg_path_storage` to `TFloriaCanvasCPU` / `Floria.Raster.Path`.
6. **`floria-toolkit`**: Rename `TFtCanvasAgg` to `TFtCanvasCPU` across `ft.canvas.pas`, `ft.window.pas`, `ft.backend.x11.pas`, `ft.backend.egl.pas`, `ft.widget.images.pas`, `ft.widget.scrollbars.pas`, `ft.widget.pas`, `ft.theme.pas`, and `ft.dialogs.pas`.
- **Exit Gate**: Full `florialib` and `floria-toolkit` compile and test suites pass with zero references to `Floria.Canvas.Agg`.

### Phase 4.6: AggPas Removal and Manifest Cleanup

**Goal**: Completely sever `fpgui-framework` from both repositories and lock the invariant in CI.

1. Delete `Floria.Canvas.Agg` (`floria.canvas.agg.pas`) and drop `ExportToAggPath` / `ImportFromAggPath` / `ToAggPath` / `FromAggPath` / `path_storage` overloads from `Floria.Path.Ops`.
2. Remove `<dependency><name>fpgui-framework</name>...</dependency>` from `florialib/project.xml` and `floria-toolkit/project.xml`.
3. Update `florialib/src/main/pascal/florialib.lpk` and `florialib/src/main/pascal/florialib.pas` umbrella list (replace `Floria.Canvas.Agg` with `Floria.Canvas.CPU`, `Floria.Font.FreeType`, and `Floria.Raster.*`).
4. Update `florialib/tools/pathbench/` and `florialib/tools/pathgolden/` build flags and sources to use `florialib` units only (removing `-Fu"$HOME/.pasbuild/repository/fpgui-framework/..."`).
5. Update `florialib/scripts/check-repo.py`:
   - Remove the `fpgui-framework` obligation in `check_dependency_docs()`.
   - Add an automated scan ensuring zero `agg_*` imports in `src/main/pascal`, `src/test/pascal`, and `tools/`, and zero `fpgui-framework` dependencies in `project.xml`.
6. Update documentation: `florialib/GEMINI.md`, `florialib/README.md`, `florialib/THIRD_PARTY_NOTICES.md`, `florialib/docs/{index,architecture,coding-style,canvas,image,text,svg}.md`, and `florialib/roadmap.md`.

---

## Verification and Acceptance Criteria

| Check | Command / Harness | Pass Criterion |
|---|---|---|
| Dependency isolation | `rg -n "uses.*agg_|fpgui-framework" florialib floria-toolkit` | Zero matches in source, test, tool, and `project.xml` files after Phase 4.6 |
| Repo consistency | `python3 florialib/scripts/check-repo.py` | Exits 0; verifies `.lpk`, `florialib.pas`, doc links, and clean dependency policy |
| `florialib` unit & integration suite | `pasbuild test` (with `xvfb-run` for GL/X11 tests) | All existing and new `Floria.Raster.*` / `Floria.Canvas.CPU` tests pass |
| `floria-toolkit` test suite | `pasbuild compile && pasbuild test` | All widget, layout, backend, and canvas tests pass under `TFtCanvasCPU` |
| Pixel parity & determinism | `tools/pathgolden` + A/B diff corpus | Deterministic scanline golden hashes; `TFloriaCanvasCPU` matches `TFloriaCanvasAgg` reference renders within sub-pixel threshold prior to AggPas deletion |
| Performance baseline | `tools/pathbench` + UI microbenchmarks | Fill, stroke, shadow, blur, and text throughput within parity band of AggPas baseline |
