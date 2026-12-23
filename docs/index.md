# florialib

**florialib** is a multi-module Object Pascal library providing foundational subsystems for desktop GUI applications, declarative FTML UIs, 2D vector graphics, and X11 window managers on Unix-like operating systems.

Developed by **Dio Affriza**, licensed under the **Mozilla Public License 2.0 (MPL 2.0)**, and built with **Pasbuild**.

---

## Subsystems Overview

`florialib` is organized as an 11-module PasBuild reactor (`core/`, `path/`, `image/`, `dom/`, `text/`, `canvas/`, `svg/`, `gpu/`, `x11/`, `toolkit/`, and `ftml/`) plus `tools/ftml-embed` and `tools/bench`:

```
  ┌─────────────────────────────────────────────────────────────────────────────────┐
  │                                    florialib                                    │
  └───┬──────────────────────┬──────────────────────────┬───────────────────────┬───┘
      │                      │                          │                       │
      ▼                      ▼                          ▼                       ▼
┌──────────────┐   ┌───────────────────────┐   ┌──────────────────┐   ┌──────────────────┐
│ CSS/XML/HTML │   │   2D Graphics & GPU   │   │ Pure-Pascal X11  │   │ Toolkit & FTML   │
├──────────────┤   ├───────────────────────┤   ├──────────────────┤   ├──────────────────┤
│ floria-dom   │   │ floria-image/path/svg │   │ floria-x11       │   │ floria-toolkit   │
│ W3C CSS L3   │   │ Native CPU Rasterizer │   │ Async X11 Wire   │   │ Windows/Widgets  │
│ XML/HTML DOM │   │ 29 Blend Modes / HDR  │   │ ICCCM/EWMH/RandR │   │ CSS Themes/Icons │
│ SVG DOM      │   │ Retained Display List │   │ XRender/SHM/Shape│   │ X11/EGL Backends │
│              │   │ EGL/GLES2 Batcher     │   │ DRI3/Present/WM  │   │ floria-ftml +    │
│              │   │ Dynamic Font & BiDi   │   │ Zero libxcb      │   │ tools/ftml-embed │
└──────────────┘   └───────────────────────┘   └──────────────────┘   └──────────────────┘
```

---

## Documentation Directory

| Document | Description |
|---|---|
| [**Architecture Overview**](architecture.md) | Subsystem layering, dependency rules, generated/first-party code, ARC lifetime, threading, and versioning. |
| [**GUI Toolkit Guide**](toolkit.md) | `floria-toolkit` windows, X11/EGL backends, widgets, CSS caching, flex/grid layout batching, dialogs, and bundled resources. |
| [**FTML Declarative Runtime Guide**](ftml.md) | `floria-ftml` core FTML units (`Floria.FTML.*`), widget hosting, reactive property sync, signal bridging, and `ftml_embed` resource generation. |
| [**FTML Core API Reference**](ftml-api.md) | `TFloriaFTMLParser`, `TFloriaFTMLEngine`, `TFloriaFTMLItem`, `TFloriaFTMLBindingManager`, and core FTML AST/runtime APIs. |
| [**Benchmarking Guide**](benchmarks.md) | `./build.sh bench` (`tools/bench`) suites, baseline comparison, deterministic checksums, and `tools/pathbench`. |
| [**CSS Subsystem Guide**](css.md) | Guide to the CSS pipeline: tokenizer, parser, AST, values, properties, selectors, and compiled cascade resolver. |
| [**XML Subsystem Guide**](xml.md) | Guide to the XML 1.0 tokenizer, DOM tree, entity handling, and `ICSSElement` bridge. |
| [**HTML Subsystem Guide**](html.md) | HTML tokenizer, parser, DOM, fragment parsing, and CSS bridge. |
| [**SVG Subsystem Guide**](svg.md) | SVG 1.1 scene graph, 2D transforms, path math, arc decomposition, and CSS styling. |
| [**X11 Wire & Extensions Guide**](x11.md) | Documentation and examples for pure-Pascal `Floria.X11.*` transport, ICCCM, EWMH, RandR, XRender, SHM, Shape, Damage, Composite, DRI3, Present, and KeySyms. |
| [**WM Framework Specification**](wm.md) | Architecture and specifications for `Floria.X11.WM` (reparenting, EWMH, virtual desktops, client management) and `Floria.X11.WM.Compositor`. |
| [**Image Subsystem Guide**](image.md) | Pure Pascal image buffer, BMP/PNG/JPEG/GIF/WebP codecs, and 32-bit BGRA raster surfaces. |
| [**Canvas & 2D Graphics Guide**](canvas.md) | 2D vector canvas (`Floria.Canvas.CPU`), blend modes, color spaces, filter graph, display lists, and GPU hardware canvas. |
| [**Text Layout & Shaping Guide**](text.md) | Rich paragraph layout (`Floria.Text.Paragraph`, UAX #14), Unicode BiDi (UAX #9), color emoji, and dynamic HarfBuzz text shaping. |
| [**Compression & Hashing**](utilities.md) | Pure Pascal Deflate/Zlib/Gzip and CRC/Adler/FNV/MurmurHash utilities. |
| [**Testing**](testing.md) | FPCUnit workflow, headless/Xvfb requirements, and `scripts/ci.sh`. |
| [**Coding Standards & Development**](coding-style.md) | Blaise Object Pascal conventions, mandatory `()` routine rules, ARC lifetime, `{$EMBED}`, and PasBuild workflow. |
| [**Third-Party Notices**](../THIRD_PARTY_NOTICES.md) | System-library attribution and dependency policy. |
| [**FTML QML-Parity Roadmap**](ftml-qml-parity-roadmap.md) | Staged plan for FTML component encapsulation, ES module imports, repeaters, and animation integration. |
| [**Skia-Parity Graphics Architecture Roadmap**](../roadmap.md) | Roadmap documenting evolution toward Skia-parity graphics and GPU vector rendering (retained with status banner). |
| [**First-Party CPU Rasterizer Roadmap**](cpu-renderer-roadmap.md) | Completed plan that replaced `fpgui-framework` (`agg_*`) with `Floria.Raster.*`, the pure font engine, and `Floria.Canvas.CPU`. |
| [**Pure Object Pascal X11 Roadmap**](x11-roadmap.md) | Completed plan that replaced `libxcb*` bindings (`bindings/`, `xcb/`) with native `floria-x11` and DRI3/Present EGL swapchains. |
| [**Windows (Win32 x86_64) Platform Roadmap**](windows-roadmap.md) | Phased engineering plan for native `windows-x86_64` support via `floria-win32`, `Floria.Toolkit.Backend.Win32`, Wine/QEMU testing, and Windows CI. |

---

## Quick Start & Building

### Prerequisites

- **Blaise Compiler** (`0.16.0+`).
- **Pasbuild** build tool (`floria-ftml` depends on `floriajs` in `~/.pasbuild/repository/`).
- Optional runtime shared libraries: `libharfbuzz` (optional text shaping), `libEGL`, `libGLESv2`, and `libgbm` (GPU/DRI3 acceleration). Neither FreeType nor `libxcb*` packages are required.

### Compiling, Installing, and Benchmarking

```bash
./build.sh install
```

`build.sh` generates pure-Pascal resource units (`Floria.Toolkit.Icons.Data`, `Floria.Toolkit.Theme.Data`), builds all 11 reactor modules, installs them into `~/.pasbuild/repository/`, and installs `ftml_embed`.

### Running the Test Suite and Benchmarks

```bash
DISPLAY=:0 ./build.sh test
./build.sh bench --suite all
```

A clean build and test execution:

```bash
./build.sh clean && DISPLAY=:0 ./build.sh test
```

---

## Library Architecture Highlights

1. **W3C Specification Alignment**:
   The CSS tokenizer and parser follow W3C CSS Syntax Level 3 (§4 and §5), supporting error recovery, escape sequence unquoting, streaming inputs, and compiled cascade rules (`TCSSStyleResolver`).

2. **ARC Object Lifetime & Ownership**:
   Compiled under Blaise ARC, objects are freed automatically when the last reference drops (`:= nil`). Collection structures (`TObjectList` with `OwnsObjects = True`, `TList<T>`) manage child lifetimes without manual `.Free()` calls, and parent back-references use `[Weak]`.

3. **Toolkit-Agnostic Element Contract**:
   The `ICSSElement` interface enables GUI widget trees (`TFtCSSElementAdapter`), XML/HTML/SVG DOM nodes, and headless mock nodes to be styled via the CSS cascading engine.

4. **X11/XCB Windowing**:
   The window manager and toolkit target native pure-Pascal X11 wire transport (`Floria.X11.*`) and X11 EGL (`DRI3` + `Present` + `GBM`) rather than `libxcb` or Xlib.
