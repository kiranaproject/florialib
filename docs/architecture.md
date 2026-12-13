# florialib Architecture

This document describes how the subsystems fit together, which dependencies are
allowed between layers, and which files are generated or vendored.

---

## 1. Layering

The library is organized as a stack. A unit may depend on units below it and on
its own layer, but should not depend on a higher layer.

```
+---------------------------------------------------------------+
| Optional declarative layer: floria-ftml (ftml/, + floriajs),    |
| tools/ftml-embed (Pascal resource unit generator)             |
+---------------------------------------------------------------+
| Desktop GUI toolkit: floria-toolkit (toolkit/)                |
| Windows, Widgets, Themes/Icons, Dialogs, X11/EGL/XDND         |
+---------------------------------------------------------------+
| Leaves: floria-xcb (xcb/) | floria-gpu (gpu/) |               |
|         floria-svg (svg/)                                     |
+---------------------------------------------------------------+
| Retained / 2D rendering: floria-canvas (canvas/)              |
| Floria.Raster.*, Floria.Canvas, Canvas.CPU, Canvas.Paragraph, |
| Floria.DisplayList.*                                          |
+---------------------------------------------------------------+
| Typography: floria-text (text/)  | Document: floria-dom (dom/)|
| Floria.Font*, Floria.Text.*      | Floria.CSS/XML/HTML.*      |
+---------------------------------------------------------------+
| Image: floria-image (image/)     | Paths: floria-path (path/) |
| Floria.Image.*                   | Floria.Path.*              |
+---------------------------------------------------------------+
| Foundation: floria-core (core/)                               |
| Floria.Errors, Geometry, Blend, ColorSpace, Hash.*,           |
| Compression.*, Unicode.BiDi                                   |
+---------------------------------------------------------------+
| Bindings: floria-bindings (bindings/)                         |
| xcb*, x11_keysymdef                                           |
+---------------------------------------------------------------+
```

---

## 2. Dependency rules

1. **Foundation units must stay small and portable.** `Floria.Blend`,
   `Floria.Geometry`, `Floria.ColorSpace`, `Floria.Hash.*`, `Floria.Compression.*`,
   and `Floria.Unicode.BiDi` form `floria-core` with zero upper-layer deps.
   `Floria.Image.Core` implements native 32-bit BGRA scanline buffers and codecs
   without depending on OpenGL, Canvas, or XCB.
2. **Style and text units must not depend on a canvas.** CSS, XML,
   HTML, BiDi, HarfBuzz, FreeType, and paragraph layout compile and test
   headless inside `floria-dom` and `floria-text`.
3. **Only GPU/toolkit presentation units may depend on EGL/GL.** `floria-gpu` owns the core OpenGL/EGL drivers (`Floria.Image.Core` delegates GPU texture cleanup through a registered releaser callback), and `floria-toolkit` implements window presentation (`Floria.Toolkit.Backend.EGL`) on top of `floria-gpu`.
4. **Only `floria-xcb` and `floria-toolkit` backends may depend on X server bindings.** Canvas, image, CSS, and text code must not link XCB.
5. **Widget implementations must avoid circular `EGL -> X11 -> Menus` dependencies.** `TFtCustomWindow` exposes virtual hooks (`SetHardwareAccelerated`) so widget units depend only on `Floria.Toolkit.Window`.
6. **Generated units are leaves.** Do not add hand-written logic to them; wrap them from first-party units instead.
7. **`floria-ftml` is optional.** `floria-toolkit` (`toolkit/`) does not depend on `floria-ftml` or `floriajs`, allowing non-FTML consumers (including `wmsama`) to build without `floriajs`.

The repository is structured as a multi-module PasBuild aggregator
(`florialib` in root `project.xml`) publishing `floria-bindings` (`bindings/`),
`floria-core` (`core/`), `floria-path` (`path/`), `floria-image` (`image/`),
`floria-dom` (`dom/`), `floria-text` (`text/`), `floria-canvas` (`canvas/`),
`floria-svg` (`svg/`), `floria-gpu` (`gpu/`), `floria-xcb` (`xcb/`),
`floria-toolkit` (`toolkit/`), and `floria-ftml` (`ftml/`), alongside `tools/ftml-embed`.

---

## 3. External package policy

Core `florialib` modules (`floria-bindings` and `floria-core` through `floria-toolkit`)
have zero external Pascal package dependencies (`fpgui-framework`, AggPas, and retired `ftpas`
are not used). Optional `floria-ftml` depends on `floriajs` in `~/.pasbuild/repository/`. System C
libraries (`libfreetype`, `libharfbuzz`, `libxcb`, `libEGL`, `libGLESv2`) are
bound dynamically or via generated thin leaves.

---

## 4. Generated units

The following units are generated from C headers with **blaise-bindgen** and are
marked `DO NOT EDIT` in their headers:

| Unit | Header / library |
|---|---|
| `xcb` | `xcb` |
| `xcb_icccm` | `xcb-icccm` |
| `xcb_ewmh` | `xcb-ewmh` |
| `xcb_randr` | `xcb-randr` |
| `xcb_render` | `xcb-render` |
| `xcb_shm` | `xcb-shm` |
| `xcb_shape` | `xcb-shape` |
| `xcb_xfixes` | `xcb-xfixes` |
| `xcb_cursor` | `xcb-cursor` |
| `xcb_keysyms` | `xcb-keysyms` |
| `x11_keysymdef` | X11 keysymdef constants |

`xcb_composite` and `xcb_damage` in `bindings/` are currently hand-written
bindings. They should be regenerated with the rest of the XCB family when the
generator supports the required requests. Xinerama queries used as a legacy
multi-head fallback are declared inline in `floria.xcb.wm.pas`.

See [tools/bindgen/README.md](../tools/bindgen/README.md) for regeneration
commands and known generator limitations.

---

## 5. Geometry and vendored code

### First-party geometry

`Floria.Geometry` owns the library's 2D value types: `TPointD`, `TRectD`,
`TPathD`, `TPathsD`, and `TFillRule`, plus `PointD`/`RectD` constructors and the
`GetBounds`, `Area`, and `PointInPolygon` helpers. Canvases, display lists, the
GPU pipeline, and text layout depend on this unit — never on a clipping engine —
for basic geometry.

Keep `TPointD` and `TRectD` field names and order stable: existing code relies
on positional construction and on `FillChar` zero-initialization of records that
embed them.

### Path engine

`Floria.Path.Engine` is the seam between the path API and the clipping
implementation. `Floria.Path.Engine.Native` is the only backend: it implements
booleans (`Floria.Path.Engine.Boolean`), offsetting
(`Floria.Path.Engine.Offset`), and simplification first-party.

The library previously vendored a Pascal port of Angus Johnson's Clipper2.
That port has been removed; no third-party source remains. Behaviour is pinned
by the golden corpus (`src/test/pascal/floria.path.golden.data.pas`), whose
expected values were captured from the reference implementation before removal.

---

## 6. Memory ownership

- AST and DOM nodes own their children through `TObjectList` instances created
  with `OwnsObjects = True`. Freeing the root frees the tree.
- Never add one object instance to two owning lists.
- `ICSSTokenListener` and `IFloriaDisplayListReceiver` implementations manage
  their own lifetime; the library's base classes return `-1` from
  `_AddRef`/`_Release` to disable reference-count auto-free.
- `TFloriaImage` owns its pixel buffer; images passed to canvas methods remain
  owned by the caller.
- `TFloriaPicture` owns its operation array and any referenced objects it was
  constructed with; callers should follow the recorder's ownership rules.

---

## 7. Threading

The library does not currently provide internal locks for its global registries
(image codecs, font manager, GPU singletons, emoji cache). Treat those as
single-threaded and synchronize externally if a process uses them from multiple
threads.

XCB connections are asynchronous; sharing one connection between threads
requires external synchronization. Each thread should normally use its own
connection.

---

## 8. Build outputs

- `target/` contains Pasbuild output, including `target/units` and the test
  runner.
- `src/main/pascal/lib/` is obsolete and must not be recreated.
- Compile with the `pic` profile (`-Cg`) when the units will be linked into a
  shared library.

---

## 9. Error handling

First-party exceptions derive from `EFloriaError` in
[`floria.errors.pas`](../core/src/main/pascal/floria.errors.pas). Backends that
cannot perform an advertised operation should raise `EFloriaNotSupported`
rather than silently doing nothing. Current examples are GPU paragraph playback
and GPU layer compositing.
