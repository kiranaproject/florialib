# florialib

**florialib** is a multi-module Object Pascal library providing foundational subsystems for desktop GUI applications, declarative FTML UIs, 2D vector graphics, and X11 window managers on Unix-like operating systems.

Developed by **Dio Affriza**, licensed under the **Mozilla Public License 2.0 (MPL 2.0)**, and built with **Pasbuild**.

---

## Subsystems Overview

`florialib` is organized as a 12-module PasBuild reactor (`bindings/`, `core/`, `path/`, `image/`, `dom/`, `text/`, `canvas/`, `svg/`, `gpu/`, `xcb/`, `toolkit/`, and `ftml/`) plus `tools/ftml-embed` and `tools/bench`:

```
  ┌─────────────────────────────────────────────────────────────────────────────────┐
  │                                    florialib                                    │
  └───┬──────────────────────┬──────────────────────────┬───────────────────────┬───┘
      │                      │                          │                       │
      ▼                      ▼                          ▼                       ▼
┌──────────────┐   ┌───────────────────────┐   ┌──────────────────┐   ┌──────────────────┐
│ CSS/XML/HTML │   │   2D Graphics & GPU   │   │  XCB & X11 WM    │   │ Toolkit & FTML   │
├──────────────┤   ├───────────────────────┤   ├──────────────────┤   ├──────────────────┤
│ floria-dom   │   │ floria-image/path/svg │   │ floria-xcb       │   │ floria-toolkit   │
│ W3C CSS L3   │   │ Native CPU Rasterizer │   │ Pure XCB Bindings│   │ Windows/Widgets  │
│ XML/HTML DOM │   │ 29 Blend Modes / HDR  │   │ ICCCM/EWMH/RandR │   │ CSS Themes/Icons │
│ SVG DOM      │   │ Retained Display List │   │ XRender/SHM/Shape│   │ X11/EGL Backends │
│              │   │ EGL/GLES2 Batcher     │   │ Window Reparent  │   │ floria-ftml +    │
│              │   │ Dynamic Font & BiDi   │   │ Desktop Helpers  │   │ tools/ftml-embed │
└──────────────┘   └───────────────────────┘   └──────────────────┘   └──────────────────┘
```

---

## Documentation Directory

| Document | Description |
|---|---|
| [**Architecture Overview**](architecture.md) | Subsystem layering, dependency rules, generated/first-party code, ARC lifetime, threading, and versioning. |
| [**GUI Toolkit Guide**](toolkit.md) | `floria-toolkit` windows, X11/EGL backends, widgets, CSS caching, flex/grid layout batching, dialogs, and bundled resources. |
| [**FTML Declarative Runtime Guide**](ftml.md) | `floria-ftml` widget hosting, reactive `floriajs` property sync, signal bridging, and `ftml_embed` resource generation. |
| [**Benchmarking Guide**](benchmarks.md) | `./build.sh bench` (`tools/bench`) suites, baseline comparison, deterministic checksums, and `tools/pathbench`. |
| [**CSS Subsystem Guide**](css.md) | Guide to the CSS pipeline: tokenizer, parser, AST, values, properties, selectors, and compiled cascade resolver. |
| [**XML Subsystem Guide**](xml.md) | Guide to the XML 1.0 tokenizer, DOM tree, entity handling, and `ICSSElement` bridge. |
| [**HTML Subsystem Guide**](html.md) | HTML tokenizer, parser, DOM, fragment parsing, and CSS bridge. |
| [**SVG Subsystem Guide**](svg.md) | SVG 1.1 scene graph, 2D transforms, path math, arc decomposition, and CSS styling. |
| [**XCB & Window Manager Guide**](xcb.md) | Documentation and examples for XCB, ICCCM, EWMH, RandR, XRender, SHM, Shape, Damage, Composite, and KeySyms. |
| [**WM Framework Specification**](wm.md) | Architecture and specifications for `Floria.XCB.WM` (reparenting, EWMH, virtual desktops, client management). |
| [**Image Subsystem Guide**](image.md) | Pure Pascal image buffer, BMP/PNG/JPEG/GIF/WebP codecs, and 32-bit BGRA raster surfaces. |
| [**Canvas & 2D Graphics Guide**](canvas.md) | 2D vector canvas (`Floria.Canvas.CPU`), blend modes, color spaces, filter graph, display lists, and GPU hardware canvas. |
| [**Text Layout & Shaping Guide**](text.md) | Rich paragraph layout (`Floria.Text.Paragraph`, UAX #14), Unicode BiDi (UAX #9), color emoji, and dynamic HarfBuzz text shaping. |
| [**Compression & Hashing**](utilities.md) | Pure Pascal Deflate/Zlib/Gzip and CRC/Adler/FNV/MurmurHash utilities. |
| [**Testing**](testing.md) | FPCUnit workflow, headless/Xvfb requirements, `LD_LIBRARY_PATH` setup, and `scripts/ci.sh`. |
| [**Coding Standards & Development**](coding-style.md) | Blaise Object Pascal conventions, mandatory `()` routine rules, ARC lifetime, `{$EMBED}`, and PasBuild workflow. |
| [**Third-Party Notices**](../THIRD_PARTY_NOTICES.md) | XCB, system-library attribution, and dependency policy. |
| [**FTML QML-Parity Roadmap**](ftml-qml-parity-roadmap.md) | Staged plan for FTML component encapsulation, ES module imports, repeaters, and animation integration. |
| [**Skia-Parity Graphics Architecture Roadmap**](../roadmap.md) | Roadmap documenting evolution toward Skia-parity graphics and GPU vector rendering (retained with status banner). |
| [**First-Party CPU Rasterizer Roadmap**](cpu-renderer-roadmap.md) | Completed plan that replaced `fpgui-framework` (`agg_*`) with `Floria.Raster.*`, `Floria.Font.FreeType`, and `Floria.Canvas.CPU`. |

---

## Quick Start & Building

### Prerequisites

- **Blaise Compiler** (`0.16.0+`).
- **Pasbuild** build tool (`floria-ftml` depends on `floriajs` in `~/.pasbuild/repository/`).
- Standard Linux X11/XCB development libraries and unversioned `.so` symlinks (`libxcb`, `libxcb-composite`, `libxcb-damage`, `libxcb-render`, `libxcb-randr`, `libxcb-shape`, `libxcb-shm`, `libxcb-xfixes`, `libxcb-cursor`, `libxcb-keysyms`, `libxcb-icccm`, `libxcb-ewmh`, `libxcb-xinerama`, `libfreetype`, `libharfbuzz`, `libEGL`, `libGLESv2`).

### Compiling, Installing, and Benchmarking

```bash
./build.sh install
```

`build.sh` generates pure-Pascal resource units (`Floria.Toolkit.Icons.Data`, `Floria.Toolkit.Theme.Data`), builds all 12 reactor modules, installs them into `~/.pasbuild/repository/`, and installs `ftml_embed`.

### Running the Test Suite and Benchmarks

```bash
DISPLAY=:0 LD_LIBRARY_PATH="/home/afumi/.local/usr/lib/x86_64-linux-gnu${LD_LIBRARY_PATH:+:${LD_LIBRARY_PATH}}" ./build.sh test
./build.sh bench --suite all
```

A clean build and test execution:

```bash
./build.sh clean && DISPLAY=:0 LD_LIBRARY_PATH="/home/afumi/.local/usr/lib/x86_64-linux-gnu${LD_LIBRARY_PATH:+:${LD_LIBRARY_PATH}}" ./build.sh test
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
   The window manager and graphics subsystem target asynchronous XCB (`libxcb`) and X11 EGL rather than Xlib.
