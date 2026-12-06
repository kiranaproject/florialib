# florialib

**florialib** is a multi-module Object Pascal library providing foundational subsystems for desktop GUI applications, declarative FTML UIs, 2D vector graphics, and X11 window managers on Unix-like operating systems.

Developed by **Dio Affriza**, licensed under the **Mozilla Public License 2.0 (MPL 2.0)**, and built with **Pasbuild**.

---

## Subsystems Overview

`florialib` is organized as a 12-module PasBuild reactor (`floria-core`, `floria-path`, `floria-image`, `floria-dom`, `floria-text`, `floria-canvas`, `floria-svg`, `floria-gpu`, `floria-xcb`, `floria-toolkit`, `floria-ftml`, and `florialib`) plus `tools/ftml-embed`:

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
| [**Architecture Overview**](architecture.md) | Subsystem layering, dependency rules, generated/vendored code, memory ownership, and threading. |
| [**CSS Subsystem Guide**](css.md) | Complete guide to the CSS pipeline: tokenizer, parser, AST, values, properties, selectors, and cascading engine. |
| [**XML Subsystem Guide**](xml.md) | Complete guide to the XML 1.0 tokenizer, DOM tree, entity handling, and ICSSElement bridge. |
| [**HTML Subsystem Guide**](html.md) | HTML tokenizer, parser, DOM, fragment parsing, and CSS bridge. |
| [**SVG Subsystem Guide**](svg.md) | High-performance SVG 1.1 scene graph, 2D transforms, path math, arc decomposition, and CSS styling. |
| [**XCB & Window Manager Guide**](xcb.md) | Documentation and code examples for XCB, ICCCM, EWMH, RandR, XRender, SHM, Shape, Damage, Composite, and KeySyms. |
| [**WM Framework Specification**](wm.md) | Architecture and specifications for Floria.XCB.WM (reparenting, EWMH, virtual desktops, client management). |
| [**Image Subsystem Guide**](image.md) | Pure Pascal image buffer, BMP/PNG/JPEG codecs, and 32-bit BGRA raster surfaces. |
| [**Canvas & 2D Graphics Guide**](canvas.md) | 2D vector canvas (`Floria.Canvas.CPU`), blend modes, color spaces, filter graph, display lists, and GPU hardware canvas. |
| [**Text Layout & Shaping Guide**](text.md) | Rich paragraph layout (`Floria.Text.Paragraph`, UAX #14), Unicode BiDi (UAX #9), color emoji, and dynamic HarfBuzz text shaping. |
| [**Compression & Hashing**](utilities.md) | Pure Pascal Deflate/Zlib/Gzip and CRC/Adler/FNV/MurmurHash utilities. |
| [**Testing**](testing.md) | FPCUnit workflow, headless/Xvfb requirements, and `scripts/ci.sh`. |
| [**Coding Standards & Development**](coding-style.md) | Object Pascal conventions, mandatory `()` routine rules, memory ownership, and Pasbuild build workflow. |
| [**Third-Party Notices**](../THIRD_PARTY_NOTICES.md) | XCB, system-library attribution, and dependency policy. |
| [**Skia-Parity Graphics Architecture Roadmap**](../roadmap.md) | Architectural roadmap documenting the evolution toward Google Skia-parity graphics and GPU vector core. |
| [**First-Party CPU Rasterizer & AggPas Removal Roadmap**](cpu-renderer-roadmap.md) | Engineering plan to replace `fpgui-framework` (`agg_*`) with `Floria.Raster.*`, `Floria.Font.FreeType`, and `Floria.Canvas.CPU`. |

---

## Quick Start & Building

### Prerequisites

- **Free Pascal Compiler** (FPC 3.2.0 or newer, recommended: FPC 3.2.3+).
- **Pasbuild** build tool (`florialib.lpk` covers core/toolkit modules; `floria-ftml` depends on `floriajs` in `~/.pasbuild/repository/`).
- Standard Linux/Unix X11 development libraries (`libxcb`, `libxcb-composite`, `libxcb-damage`, `libxcb-render`, `libxcb-randr`, `libxcb-shape`, `libxcb-shm`, `libxcb-xfixes`, `libxcb-cursor`, `libxcb-keysyms`, `libxcb-icccm`, `libxcb-ewmh`, `libxcb-xinerama`, `libfreetype`, `libharfbuzz`, `libEGL`, `libGLESv2`).

### Compiling and Installing

```bash
./build.sh install
```

`build.sh` compiles resource bundles (`ft_icons.res`, `ft_themes.res`), builds all 12 reactor modules with `-Cg` (Position-Independent Code), installs them into `~/.pasbuild/repository/`, and installs `ftml_embed`.

### Running the Test Suite

```bash
./build.sh test
```

A clean build and test execution:

```bash
pasbuild clean && ./build.sh test
```

### Using in Lazarus IDE

Open `florialib/src/main/pascal/florialib.lpk` in Lazarus, click **Compile**, and add it as a required package in your project. `florialib.lpk` depends only on the RTL/FCL and contains pure Object Pascal units (excluding optional `floria-ftml`).

---

## Library Architecture Highlights

1. **Strict W3C Specification Compliance**:
   The CSS tokenizer and parser follow the official W3C CSS Syntax Level 3 specifications (§4 and §5), accurately supporting error recovery, escape sequence unquoting, and streaming inputs.

2. **Clean Memory Ownership Model**:
   All collection structures (`TObjectList` from `Contnrs`) maintain strict ownership semantics (`OwnsObjects = True`). Freeing a root stylesheet node or a style resolver automatically cascades and frees all descendants without memory leaks.

3. **Toolkit-Agnostic Element Contract**:
   The `ICSSElement` interface enables arbitrary GUI widget trees, window trees, or headless mock nodes to be styled via the CSS cascading engine.

4. **Zero Xlib Dependency**:
   The window manager and graphics subsystem relies exclusively on modern, asynchronous, thread-safe XCB C libraries rather than legacy Xlib.
