# florialib

An Object Pascal library providing foundational subsystems for desktop GUI applications, 2D vector graphics, declarative FTML UIs, and X11 window managers.

Developed by **Dio Affriza** &bull; Licensed under the **Mozilla Public License 2.0 (MPL 2.0)** &bull; Built with **Pasbuild**.

[![Blaise](https://img.shields.io/badge/Language-Blaise%20Compiler%200.16.0%2B-blue.svg)](docs/coding-style.md)
[![License: MPL 2.0](https://img.shields.io/badge/License-MPL%202.0-brightgreen.svg)](https://opensource.org/licenses/MPL-2.0)
[![Tests](https://img.shields.io/badge/Tests-full%20suite-success.svg)](docs/testing.md)

`florialib` is organized as a 12-module PasBuild reactor (`florialib`) plus `tools/ftml-embed` and `tools/bench`. Following the consolidation of the former `ftpas` bindings and Object Pascal widget implementation, Pascal desktop applications link statically against `florialib`'s `floria-toolkit` and optional `floria-ftml` modules (`libft.so` in sibling repository `ft` / `floria-toolkit` serves only the C ABI). On Linux, windowing and GPU presentation target X11/XCB and EGL exclusively.

---

## Reactor Modules

| Directory | Module (`project.xml`) | Purpose |
|---|---|---|
| `core/` | `floria-core` | Errors, geometry primitives (`Floria.Geometry`), blend contracts (`Floria.Blend`), color spaces, compression codecs, hashing, and Unicode BiDi (`Floria.Unicode.BiDi`). |
| `path/` | `floria-path` | First-party boolean path operations, path offsetting, simplification, and stroke/SVG adapters (`Floria.Path.*`). |
| `image/` | `floria-image` | 32-bit BGRA raster buffers (`TFloriaImage`), pure Pascal PNG/BMP/JPEG/GIF/WebP codecs, and multi-pass blur (`Floria.Image.*`). |
| `dom/` | `floria-dom` | W3C CSS Syntax L3 parser/cascade (`Floria.CSS.*`), XML (`Floria.XML.*`), and HTML (`Floria.HTML.*`) DOM engines. |
| `text/` | `floria-text` | FreeType dynamic glyph loader (`Floria.Font.FreeType`), HarfBuzz shaping (`Floria.Text.HarfBuzz`), color emoji, and UAX #14 paragraph layout (`Floria.Text.Paragraph`). |
| `canvas/` | `floria-canvas` | 2D CPU vector rasterizer (`Floria.Raster.*`, `Floria.Canvas.CPU`), filter graph (`Floria.Raster.Filter`), and retained display lists with R-Tree tile caching (`Floria.DisplayList.*`). |
| `svg/` | `floria-svg` | SVG 1.1 DOM scene graph, transforms, gradients, and vector rasterization (`Floria.SVG.*`). |
| `gpu/` | `floria-gpu` | Dynamic OpenGL/GLES2 loader (`Floria.GL`), X11 EGL contexts (`Floria.GPU.Context`), batched SDF shaders, GPU tessellator, and `Floria.Canvas.GL`. |
| `bindings/` | `floria-bindings` | XCB and X11 C-header bindings (`xcb`, `xcb_icccm`, `xcb_ewmh`, `xcb_randr`, `xcb_render`, `xcb_shm`, `xcb_shape`, `xcb_xfixes`, `xcb_composite`, `xcb_damage`, `xcb_cursor`, `xcb_keysyms`, `x11_keysymdef`). |
| `xcb/` | `floria-xcb` | First-party XCB helpers (`Floria.XCB.Render.Pictures`), reparenting WM (`Floria.XCB.WM`), and compositor (`Floria.XCB.WM.Compositor`). |
| `toolkit/` | `floria-toolkit` | Native Object Pascal GUI toolkit (`Floria.Toolkit.*`): windows, widgets, CSS themes, SVG icons, animations, dialogs, XDND, and X11/EGL backends. |
| `ftml/` | `floria-ftml` | Optional declarative FTML runtime (`Floria.Toolkit.FTML*`), signal bridging, reactive `floriajs` property sync, `TFtFTMLWindow`, and `TFtFTMLForm`. |

Companion CLI tools:
- [tools/ftml-embed/src/main/pascal/ftml_embed.pas](tools/ftml-embed/src/main/pascal/ftml_embed.pas): generates Pascal resource units (`bin/ftml_embed --out <unit.pas>`) registering `.ftml` and script documents via `Floria.Toolkit.FTML.Res` (or apps can embed files directly with Blaise `{$EMBED}` / `{$EMBEDSTR}`).
- [tools/bench/src/main/pascal/floria_bench.pas](tools/bench/src/main/pascal/floria_bench.pas): runs subsystem microbenchmarks (`css`, `layout`, `ftml`, `canvas`, `text`, `gpu`, `path`) with deterministic checksum checks and JSON baseline comparison.

---

## Key Subsystems

### 1. W3C CSS Styling & Cascading Engine (`Floria.CSS.*`)

A complete, end-to-end CSS implementation written in Object Pascal following W3C specifications:

```
floria.css.types       (Tokens, token types, position tracking, listener interface)
      ↓
floria.css.tokenizer   (Streaming push tokenizer conforming to W3C CSS Syntax Level 3 §4)
      ↓
floria.css.ast         (AST nodes with automatic cascaded memory ownership)
      ↓
floria.css.parser      (W3C CSS Syntax Level 3 §5 parser)
      ↓
floria.css.values      (Typed values: TCSSColor, TCSSLength, TCSSBox, TCSSBorderSide, layout enums)
      ↓
floria.css.properties  (70+ canonical property IDs, metadata, style declarations, style blocks)
      ↓
floria.css.selectors   (Compound/complex selectors, specificity (A,B,C), combinators)
      ↓
floria.css.cascade     (ICSSElement abstraction, right-to-left matching, cascade resolver)
```

- **Push Tokenizer**: Full W3C CSS Syntax Level 3 §4 compliance, supporting 25 token types, streaming chunks, unicode escape sequence decoding, and resilient error recovery.
- **AST & Memory Hierarchy**: Ownership cascades cleanly through the AST (`TObjectList` with `FreeObjects = True`). Freeing the root stylesheet frees all descendant rules and declarations safely.
- **Rich Typed Values**:
  - `TCSSColor`: 32-bit RGBA, hex `#RGB`, `#RGBA`, `#RRGGBB`, `#RRGGBBAA`, `rgb(...)` / `rgba(...)` (including CSS Color 4 space/slash syntax `rgb(255 128 0 / 0.5)`), and named CSS colors.
  - `TCSSLength`: Pixel conversion (`ToPixels()`), units (`px`, `em`, `rem`, `%`, `pt`, `vw`, `vh`), `auto`, `inherit`, `initial`, `unset`.
  - `TCSSBox`: 4-sided box model handling 1, 2, 3, and 4-value CSS shorthands.
  - `TCSSBorderSide`: Width, style, and color composite parsing.
  - Enums for display (`block`, `inline`, `flex`, `grid`, etc.), position, overflow, visibility, flexbox, text alignment, and font styling.
- **Property Model & Shorthand Expansion**:
  - 70+ canonical property IDs mapped with inheritance and shorthand metadata.
  - Automatic expansion of shorthands (`margin`, `padding`, `border`, `border-radius`, `border-top`..`left`).
- **W3C Selectors & Specificity**:
  - Specificity calculation `(A, B, C)` where `A` = IDs, `B` = classes/attributes/pseudos, `C` = types/elements.
  - Combinators: descendant (` `), child (`>`), adjacent sibling (`+`), general sibling (`~`).
  - Attribute operators: `[attr]`, `[attr=val]`, `[attr~=val]`, `[attr|=val]`, `[attr^=val]`, `[attr$=val]`, `[attr*=val]`.
  - Pseudo-classes: `:hover`, `:active`, `:focus`, `:first-child`, `:last-child`, `:disabled`, etc.
- **Cascade & Style Resolver**:
  - Toolkit-agnostic element contract (`ICSSElement`) and reference tree node (`TCSSMockElement`).
  - Right-to-left matching engine.
  - Cascading resolution ordering: `!important` &gt; Specificity `(A, B, C)` &gt; Source order.
  - Automatic inheritance of styling properties (`color`, `font-family`, `font-size`, `visibility`, etc.) from parent elements.

---

### 2. XCB Bindings (`bindings/`) & X11 Window Manager Suite (`Floria.XCB.*`)

A Pascal binding suite in `bindings/` (`xcb*`, `x11_keysymdef`) paired with first-party WM and compositing layers in `xcb/` (`floria-xcb`):

- **Core XCB (`bindings/src/main/pascal/xcb.pas`)**: Asynchronous connections, window creation, graphics contexts, events, atoms, and errors.
- **ICCCM 2.0 Protocol (`bindings/src/main/pascal/xcb_icccm.pas`)**: Window manager protocols (`WM_PROTOCOLS`, `WM_DELETE_WINDOW`), window hints, and normal size hints.
- **EWMH / NetWM (`bindings/src/main/pascal/xcb_ewmh.pas`)**: Desktop integration (`_NET_SUPPORTED`, `_NET_CLIENT_LIST`, `_NET_ACTIVE_WINDOW`, window types, window states, and struts).
- **RandR Multi-Monitor (`bindings/src/main/pascal/xcb_randr.pas`)**: Dynamic screen resources, CRTCs, outputs, resolutions, and multi-display management.
- **XRender 2D Compositing (`bindings/src/main/pascal/xcb_render.pas`, `floria.xcb.render.pictures.pas`)**: Alpha blending, picture formats, geometric primitives, glyph sets, and scaled server-side compositing.
- **Shared Memory (`bindings/src/main/pascal/xcb_shm.pas`)**: Zero-copy XSHM framebuffers for blitting software-rendered pixel buffers directly to the X server.
- **Non-Rectangular Windows (`bindings/src/main/pascal/xcb_shape.pas`)**: Window shaping masks for rounded corners, shaped titlebars, and custom window borders.
- **XFixes (`bindings/src/main/pascal/xcb_xfixes.pas`)**: Cursor visibility, pointer tracking, and server-side damage/region handling.
- **Cursor & Keysyms (`bindings/src/main/pascal/xcb_cursor.pas`, `xcb_keysyms.pas`, `x11_keysymdef.pas`)**: Themed cursor loading and hardware keycode-to-keysym translation.
- **WM & Compositor (`floria.xcb.wm.pas`, `floria.xcb.wm.compositor.pas`)**: Reparenting frame geometry, virtual workspaces, titlebar drag interaction, damage tracking, and client window lifecycle.

---

### 3. XML & SVG 1.1 Vector Graphics Subsystem (`Floria.XML.*`, `Floria.SVG.*`)

- **Pure Pascal XML 1.0 Parser**: Streaming tokenizer, DOM tree, entity encoding/decoding, and `ICSSElement` bridge for CSS styling.
- **SVG Scene Graph**: SVG DOM with `<path>`, `<rect>`, `<circle>`, `<ellipse>`, `<line>`, `<polygon>`, `<g>`, `<defs>`, and `<use>`.
- **Affine Transforms & Path Math**: 2D transform matrices, SVG compact path tokenizer, Bezier curves, arc decomposition, and linear/radial gradients.
- **Vector Rasterizer (`floria.svg.rasterizer.pas`)**: Converts SVG DOM trees directly onto anti-aliased 32-bit pixel surfaces using `Floria.Canvas.CPU`.

---

### 4. Pure Pascal Image Codecs (`Floria.Image.*`)

- **Zero External C Image Libraries**: Built-in pure Pascal readers and writers (with dynamic `libwebp` binding option where applicable).
- **Supported Formats**:
  - **PNG** (`floria.image.png.pas`): 8-bit truecolor RGBA with deflate/zlib decompression and filter un-filtering.
  - **BMP** (`floria.image.bmp.pas`): 24-bit and 32-bit BMP round-trip decoding and encoding.
  - **JPEG** (`floria.image.jpeg.pas`): Baseline JPEG parsing and marker extraction.
  - **GIF / WebP** (`floria.image.gif.pas`, `floria.image.webp*.pas`): Animated/indexed GIF and WebP decoding/encoding.
- **Core Image Surface (`floria.image.core.pas`)**: 32-bit BGRA pixel buffers (`TFloriaImage`), bilinear scaling, and format auto-detection.

---

### 5. First-Party 2D Vector Canvas & Rasterizer (`Floria.Canvas.CPU`, `Floria.Raster.*`, `Floria.Font.*`)

- **Analytic Scanline Vector Rasterizer (`Floria.Raster.*`)**: Pure Object Pascal 24.8 fixed-point scanline cell rasterizer, Bezier flattening, stroke expansion, linear/radial gradient LUT spans, and clipped/bilinear image blitting (`TFloriaCanvasCPU`).
- **Multi-Pass Blur (`floria.image.blur.pas`)**: Box/Gaussian approximations with downsampling, bilinear upsampling, and rounded-corner boundary clipping.
- **Dynamic FreeType Font Engine (`floria.font.pas`, `floria.font.freetype.pas`)**: Runtime loading of `libfreetype.so.6`, persistent glyph cache, gamma correction, and fontconfig fallback chaining.

---

### 6. Extended Blend Modes & Physical Linear Color Pipeline (`Floria.Blend`, `Floria.Raster.Blend`, `Floria.ColorSpace`)

- **29 W3C & Skia Blend Modes**:
  - 14 Porter-Duff & Arithmetic: `Clear`, `Src`, `Dst`, `SrcOver`, `DstOver`, `SrcIn`, `DstIn`, `SrcOut`, `DstOut`, `SrcATop`, `DstATop`, `Xor`, `Plus`, `Modulate`.
  - 11 Separable Color: `Multiply`, `Screen`, `Overlay`, `Darken`, `Lighten`, `ColorDodge`, `ColorBurn`, `HardLight`, `SoftLight`, `Difference`, `Exclusion`.
  - 4 Non-Separable HSL: `Hue`, `Saturation`, `Color`, `Luminosity`.
- **Color Spaces & HDR Types (`floria.colorspace.pas`)**:
  - Standard spaces: sRGB, Linear sRGB, Display P3, Rec. 2020, Adobe RGB (1998).
  - Transfer functions: Linear, sRGB (IEC 61966-2-1), Gamma 2.2 / 2.8, SMPTE ST 2084 PQ (HDR10), ITU-R BT.2100 HLG.
  - High-precision pixels: `TRgbaF16` (64-bit half-precision IEEE 754) and `TRgbaF32` (128-bit single-precision float).
  - Physical linear-light compositing avoids dark fringing around anti-aliased edges.

---

### 7. Composable Filter Graph (`Floria.Raster.Filter`)

- **Non-Destructive Filter Tree (`floria.raster.filter.pas`)**:
  - `TBlurFilter`: 3-pass Gaussian, Box blur, and Dual Kawase blur.
  - `TColorMatrixFilter`: 4x5 color matrix transforms with presets for Grayscale, Invert, Sepia, Saturation, Brightness, and Contrast.
  - `TDropShadowFilter`: Configurable offset, sigma blur, tint color, and composite mode.
  - `TMorphologyFilter`: Mathematical morphology operators (Dilate / Erode).
  - `TDisplacementMapFilter`: SVG `<feDisplacementMap>` sub-pixel bilinear sampling.
  - Fluent pipelining with `Compose` and `Composite`.

---

### 8. Boolean Path Operations & Vector Math (`Floria.Path.*`)

- **First-party pure Object Pascal path engine**: booleans (`Floria.Path.Engine.Boolean` with `MinY`-sorted pairwise sweep broadphase), offsetting (`Floria.Path.Engine.Offset`), and simplification, with no vendored third-party source. Geometry value types live in `Floria.Geometry`.
- **High-Level `TFloriaPath`**:
  - Primitives: `MoveTo`, `LineTo`, `QuadTo`, `CubicTo` (adaptive de Casteljau subdivision), `ArcTo`, and `Close`.
  - Boolean operations: `Union`, `Difference`, `Intersect`, and `XorOp`.
  - Path offset / inflation: `Inflate` with Miter, Round, Bevel joins and Butt, Square, Round caps.
  - Simplification: Douglas-Peucker contour reduction.
  - Two-way interop with SVG path data strings (`d="..."`).

---

### 9. Rich Paragraph Layout Engine (`Floria.Text.Paragraph`)

- **Multi-Style Spans**: Fluent `TFloriaParagraphBuilder` (`PushStyle`, `PopStyle`, `AddText`, `AddPlaceholder`, `Build`) managing independent styles per span.
- **Unicode Line Breaking (UAX #14)**: Multilingual line breaking, whitespace wrapping, CJK ideographs/Kana/Hangul boundary breaks, Kinsoku Shori punctuation rules, and soft hyphens.
- **Paragraph Formatting & Alignment**: Left, Right, Center, Justify, LTR/RTL text direction, `TextIndent`, `MaxLines`, and ellipsis overflow (`ftoEllipsis`).
- **Inline Placeholders & Hit-Testing**: Support for embedded badges/chips, `GetPositionForOffset` for caret positioning, and `GetRectsForRange` for multi-line selection bounding boxes.

---

### 10. Retained Display Lists & Scene Graph Caching (`Floria.DisplayList.*`)

- **`TFloriaPicture` & `TFloriaPictureRecorder`**: Semantic command recording, affine 2D transform stack, viewport culling, and visitor playback.
- **Analytical Clip Chains (`Floria.DisplayList.Clip`)**: WebRender-style analytical SDF clip evaluation in uniforms/shaders, bypassing offscreen FBO allocation.
- **2D R-Tree Spatial Acceleration (`Floria.DisplayList.Spatial`)**: Logarithmic spatial indexing with quadratic split algorithm for damage-region queries and viewport culling.
- **Retained Picture Tile Caching (`Floria.DisplayList.Cache`)**: 2D grid tile cache with selective damage invalidation (`InvalidateRect`) and LRU memory management, enabling zero-CPU-redraw scrolling.

---

### 11. Hardware-Accelerated GPU Vector Core (`Floria.GL`, `Floria.GPU.*`, `Floria.Canvas.GL`)

- **Dynamic OpenGL / GLES Loader (`Floria.GL`)**: Pure Pascal dynamic loader via `dynlibs` (`libGLESv2.so.2` / `libGL.so.1`) and `eglGetProcAddress`.
- **EGL Presentation Driver (`Floria.GPU.Context`)**: Native X11 EGL 1.4/1.5 context management, VSync synchronization (`eglSwapInterval`), and offscreen PBuffers.
- **Dynamic Texture Atlas & Fallback Rasterizer (`Floria.GPU.Atlas`)**: Skyline bin-packing atlas with `Floria.Canvas.CPU` rasterization for complex vector glyphs.
- **Instanced Quad & Vertex Batching (`Floria.GPU.Batch`)**: Draw-call coalescing streaming 64-byte std140-aligned vertices to GPU VBOs.
- **AOT Precompiled Mega-Shaders (`Floria.GPU.Shaders`)**: Zero runtime JIT compilation; SDF analytical rounded rectangles, borders, box shadows, linear gradients, and in-shader clip chains.
- **Native GPU Path Tessellation (`Floria.GPU.Tessellator`)**: Single-pass stroke extrusion with Miter/Round/Bevel joins, ear-clipping polygon triangulation, and 1px analytic AA boundary skirts.
- **Polymorphic GPU Canvas (`Floria.Canvas.GL`)**: Implements canvas operations backed by hardware acceleration. SVG rendering uses an offscreen `Floria.Canvas.CPU` pass; GPU paragraph and layer playback raise `EFloriaNotSupported` rather than failing silently (see the canvas guide).

---

### 12. Compression & Hashing Utilities (`Floria.Compression`, `Floria.Hash`)

- **Pure Pascal Compression**: Streaming BitStream, Huffman trees, Deflate, Zlib, and Gzip codecs.
- **Hashing**: CRC16, CRC32, CRC64, Adler32, FNV-1a, and MurmurHash3 algorithms.

---

### 13. Internationalized Text Layout & Shaping (`Floria.Unicode.BiDi`, `Floria.Text.HarfBuzz`)

- **Unicode Bidirectional Algorithm (UAX #9)**: Pure Pascal implementation handling mixed LTR and RTL scripts (Arabic, Hebrew, Persian, Latin), weak/neutral character resolution, bracket pairing, and glyph mirroring.
- **Dynamic HarfBuzz OpenType Shaper**: Dynamically loads `libharfbuzz.so.0` via `dynlibs` (zero hard binary dependency; automatic fallback if unavailable). Shapes ligatures (`liga`, `calt`), cursive Arabic connections, and mark placement.

---

### 14. Desktop GUI Toolkit (`Floria.Toolkit.*` in `toolkit/`)

- **Windows & Backends (`Floria.Toolkit.Window`, `Floria.Toolkit.Backend.X11`, `Floria.Toolkit.Backend.EGL`)**: Native XCB windows with optional EGL/GLES2 presentation, dirty-rectangle tracking, modal dialogs, XDnD drag-and-drop, clipboard/primary selection, struts, and deadline-paced timers/event filters.
- **Widgets & Layouts (`Floria.Toolkit.Widget.*`)**: Buttons, switches, checkboxes, radio buttons, comboboxes, segmented controls, sliders, progress bars, text labels, single/multi-line inputs, URL/path bars, notebooks, splitters, tables, treeviews, iconviews, rulers, scrubbers, flex/grid/form layouts, menus, and file/message dialogs.
- **Bundled Icons & CSS Themes (`toolkit/src/main/resources/`)**: Generated into pure-Pascal resource units (`Floria.Toolkit.Icons.Data`, `Floria.Toolkit.Theme.Data`) by `scripts/generate-toolkit-resources.py`.
- **Layout Batching & Style Cache**: `TFtStyleSheet` caches resolved styles per theme/element key; `TFtWidget.BeginLayoutUpdate()` / `EndLayoutUpdate()` coalesce multi-property updates in flex and grid layouts.

---

### 15. Declarative FTML Host (`Floria.Toolkit.FTML*` in `ftml/` + `tools/ftml-embed`)

- **Reactive UI Runtime**: Parses FTML trees using optional dependency `floriajs`, maps declarative components to native `Floria.Toolkit.*` widgets, dispatches `on*` JavaScript signals, and hosts `TFtFTMLWindow` / `TFtFTMLForm`.
- **Resource Embedding (`tools/ftml-embed`)**: Generates Pascal resource units (`--out <file.pas>`) from `.ftml` and script sources for registration in `Floria.Toolkit.FTML.Res`. Binary `.res` output is not supported under Blaise.

---

## Building and Testing

### Requirements

- **Blaise Compiler**: Blaise `0.16.0+` (e.g., `~/.local/bin/blaise`).
- **Pasbuild**: Pascal build tool (`floria-ftml` requires `floriajs` installed in `~/.pasbuild/repository/`).
- **XCB Development Symlinks**: Unversioned `.so` symlinks (`libxcb-icccm.so`, `libxcb-ewmh.so`, etc.) exposed via `LIBRARY_PATH` at link time and `LD_LIBRARY_PATH` at runtime when running tests directly.
- **System Libraries**: `libxcb`, `libxcb-composite`, `libxcb-damage`, `libxcb-randr`, `libxcb-render`, `libxcb-shape`, `libxcb-shm`, `libxcb-xfixes`, `libxcb-cursor`, `libxcb-keysyms`, `libxcb-icccm`, `libxcb-ewmh`, `libxcb-xinerama`, `libfreetype`, `libharfbuzz` (optional at runtime), `libEGL`, `libGLESv2` (optional at runtime for GPU acceleration).

### Versioning Convention

- Branches follow `major.minor.revision`: `main` carries odd minor snapshot versions (currently `0.3.1-SNAPSHOT` in `project.xml`), while release branches carry even minor versions (e.g. `0.2.x` on `release/0.2`).

### Build Commands

```bash
# Check unit headers, doc links, and tracked artifacts
python3 scripts/check-repo.py

# Compile all 12 reactor modules (plus tools/ftml-embed) and install to ~/.pasbuild/repository/
./build.sh install

# Run the complete reactor test suite across all 12 modules
DISPLAY=:0 LD_LIBRARY_PATH="/home/afumi/.local/usr/lib/x86_64-linux-gnu${LD_LIBRARY_PATH:+:${LD_LIBRARY_PATH}}" ./build.sh test

# Run subsystem microbenchmarks
./build.sh bench --suite all

# Clean target artifacts across all reactor modules
./build.sh clean
```

To build or test a single module without rebuilding downstream `floria-ftml` / `floriajs` (for example `floria-toolkit`), select the module with `-m`:

```bash
pasbuild install -m floria-toolkit --compiler ~/.local/bin/blaise
DISPLAY=:0 pasbuild test -m floria-toolkit --compiler ~/.local/bin/blaise
```

---

## Detailed Documentation

Comprehensive guides and specifications are available in the [`docs/`](docs/) directory:

- [**Documentation Overview**](docs/index.md)
- [**Architecture Overview**](docs/architecture.md)
- [**GUI Toolkit Guide**](docs/toolkit.md)
- [**FTML Declarative Runtime Guide**](docs/ftml.md)
- [**Benchmarking Guide**](docs/benchmarks.md)
- [**CSS Subsystem Documentation**](docs/css.md)
- [**XML Subsystem Guide**](docs/xml.md)
- [**HTML Subsystem Guide**](docs/html.md)
- [**SVG Subsystem Guide**](docs/svg.md)
- [**Image Subsystem Guide**](docs/image.md)
- [**Canvas & 2D Graphics Guide**](docs/canvas.md)
- [**Text Layout & Shaping Guide**](docs/text.md)
- [**XCB & Window Manager Guide**](docs/xcb.md)
- [**WM Framework Specification**](docs/wm.md)
- [**Compression & Hashing**](docs/utilities.md)
- [**Testing**](docs/testing.md)
- [**Coding Standards & Development Guide**](docs/coding-style.md)
- [**FTML QML-Parity Roadmap**](docs/ftml-qml-parity-roadmap.md)
- [**Third-Party Notices**](THIRD_PARTY_NOTICES.md)
- [**Skia-Parity Graphics Architecture Roadmap**](roadmap.md)

---

## License

This project is licensed under the **Mozilla Public License 2.0 (MPL 2.0)** &bull; See the [LICENSE](LICENSE) file for details.
