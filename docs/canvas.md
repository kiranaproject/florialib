# Floria.Canvas.CPU and 2D Graphics Subsystem

## 1. Overview and Architecture

`Floria.Canvas.CPU` is a pure Object Pascal 2D vector and raster graphics canvas built on top of **`Floria.Raster.*`** (scanline cell rasterization, direct stroking, gradients, bilinear image sampling) and integrated natively with `florialib`'s core units:
- **`Floria.Canvas.CPU`**: 2D anti-aliased canvas rendering to 32-bit BGRA raster buffers (`TFloriaImage` / `TFloriaRasterBuffer`).
- **`Floria.Image.Blur`**: Multi-pass downsampled box blur with bilinear reconstruction and rounded corner masking.
- **`Floria.Font.Engine` & `Floria.Font`**: Pure Object Pascal TrueType/CFF font engine and glyph cache with DPI scaling, stem darkening, and fallback chaining (no `libfreetype` dependency).
- **`Floria.SVG.Rasterizer`**: Vector rasterizer that maps `TSVGDocument` and `TSVGElement` scenes directly onto `Floria.Canvas.CPU`.

```
                        ┌─────────────────────────────────┐
                        │      TFloriaImage (BGRA32)      │
                        └───────────────┬─────────────────┘
                                        │ TFloriaRasterBuffer
                                        ▼
                        ┌─────────────────────────────────┐
                        │        TFloriaCanvasCPU         │
                        └───────┬─────────────────┬───────┘
                                │                 │
            ┌───────────────────┴───┐         ┌───┴────────────────────┐
            ▼                       ▼         ▼                        ▼
  ┌───────────────────┐   ┌───────────────────┐ ┌───────────────────┐  ┌───────────────────┐
  │ Vector Primitives │   │ Floria.Image.Blur │ │    Floria.Font    │  │ Floria.SVG.Raster │
  ├───────────────────┤   ├───────────────────┤ ├───────────────────┤  ├───────────────────┤
  │ • Lines & Rects   │   │ • Fast box blur   │ │ • Glyph Cache     │  │ • SVG DOM render  │
  │ • Rounded corners │   │ • Rounded rect    │ │ • DPI scaling     │  │ • Linear / Radial │
  │ • Outlines & Join │   │ • Zero artifacts  │ │ • CJK Fallback    │  │   gradient LUTs   │
  │ • Drop shadows    │   │ • SIMD-friendly   │ │ • Gamma / dark    │  │ • Path curves     │
  └───────────────────┘   └───────────────────┘ └───────────────────┘  └───────────────────┘
```

---

## 2. Drawing on a Canvas

### Creating and Clearing

```pascal
uses
  Floria.Image.Core, Floria.Canvas.CPU;

var
  Img: TFloriaImage;
  Canvas: TFloriaCanvasCPU;
begin
  Img := TFloriaImage.Create(800, 600);
  try
    Canvas := TFloriaCanvasCPU.Create(Img);
    try
      // Clear with RGB [0..1]
      Canvas.Clear(0.15, 0.15, 0.18);

      // Draw anti-aliased shapes
      Canvas.DrawRoundedRect(50, 50, 200, 100, 12.0, 0.2, 0.5, 0.9, 1.0);
      Canvas.DrawRoundedRectOutline(50, 50, 200, 100, 12.0, 2.0, 1.0, 1.0, 1.0, 0.8);
    finally
      Canvas := nil;
    end;

    // Save directly to PNG using pure Pascal writer
    Img.SaveToFile('output.png', fifPNG);
  finally
    Img := nil;
  end;
end;
```

---

## 3. Advanced Features

### Drop Shadows & Rounded Rectangles
`DrawShadow` computes multiple feathered alpha steps:
```pascal
Canvas.DrawShadow(X, Y, W, H, Radius, OffsetX, OffsetY, BlurRadius, ShadowR, ShadowG, ShadowB, ShadowOpacity);
```

### Clipping Stacks
Supports both rectangular and rounded rectangle clipping:
```pascal
Canvas.PushClipRoundedRect(100, 100, 400, 300, 16.0);
try
  // Anything drawn here is clipped cleanly to the rounded card
finally
  Canvas.PopClipRoundedRect();
end;
```

### Image Blitting & Scaling
Draws `TFloriaImage` onto the canvas with alpha blending and bilinear scaling:
```pascal
Canvas.DrawImage(10, 10, MySubImage, 0.9);
Canvas.DrawImageScaled(100, 100, 300, 200, MySubImage, 1.0);
```

### SVG Rendering
Render vector SVGs directly onto the canvas:
```pascal
uses
  Floria.SVG.DOM, Floria.SVG.Parser, Floria.SVG.Rasterizer;

var
  Doc: TSVGDocument;
begin
  Doc := TSVGParser.ParseFile('icon.svg');
  try
    TFloriaSVGRenderer.Render(Canvas, Doc, 50, 50, 64, 64);
  finally
    Doc := nil;
  end;
end;
```

---

## 4. Extended 29 W3C & Skia Blend Modes

`Floria.Blend` defines `TFloriaBlendMode` and `Floria.Raster.Blend` implements the software compositing kernels for 29 standard 2D blend modes:
- **Porter-Duff & Arithmetic (14)**: `fbmClear`, `fbmSrc`, `fbmDst`, `fbmSrcOver`, `fbmDstOver`, `fbmSrcIn`, `fbmDstIn`, `fbmSrcOut`, `fbmDstOut`, `fbmSrcATop`, `fbmDstATop`, `fbmXor`, `fbmPlus`, `fbmModulate`.
- **Separable Color (11)**: `fbmMultiply`, `fbmScreen`, `fbmOverlay`, `fbmDarken`, `fbmLighten`, `fbmColorDodge`, `fbmColorBurn`, `fbmHardLight`, `fbmSoftLight`, `fbmDifference`, `fbmExclusion`.
- **Non-Separable HSL (4)**: `fbmHue`, `fbmSaturation`, `fbmColor`, `fbmLuminosity`.

```pascal
Canvas.SetBlendMode(fbmOverlay);
Canvas.DrawImage(0, 0, OverlayTexture, 0.75);
Canvas.SetBlendMode(fbmSrcOver); // Reset to default
```

---

## 5. Color Spaces & Linear-Light Pipeline

`Floria.ColorSpace` provides high-precision color management and HDR pixel formats:
- **Supported Gamuts**: sRGB, Linear sRGB, Display P3, Rec. 2020, Adobe RGB.
- **Transfer Functions**: IEC 61966-2-1 piecewise sRGB, Pure Gamma (2.2, 2.8), SMPTE ST 2084 PQ (HDR10), ITU-R BT.2100 HLG.
- **High-Precision Formats**:
  - `TRgbaF16`: 64-bit IEEE 754 half-precision float per pixel.
  - `TRgbaF32`: 128-bit single-precision float per pixel.
- **Physical Linear Blending**: `FloriaBlendPixelLinear` evaluates blend operations in physical linear light, completely eliminating dark muddy halos around anti-aliased boundaries.

---

## 6. Composable Filter Graph

`Floria.Raster.Filter` allows non-destructive image filter pipelining:
- **`TBlurFilter`**: Gaussian blur (3-pass Central Limit Theorem $O(1)$), fast box blur, or Dual Kawase blur.
- **`TColorMatrixFilter`**: $4 \times 5$ color transformation matrix with presets (`fcmGrayscale`, `fcmInvert`, `fcmSepia`, `fcmSaturation`).
- **`TDropShadowFilter`**: Configurable offset $(DX, DY)$, blur sigma, and shadow color.
- **`TMorphologyFilter`**: Mathematical morphology operators (Dilate / Erode).
- **`TDisplacementMapFilter`**: SVG `<feDisplacementMap>` sub-pixel bilinear sampling.

```pascal
var
  Blur: TBlurFilter;
  Shadow: TDropShadowFilter;
  Pipeline: TFloriaImageFilter;
  ResultImg: TFloriaImage;
begin
  Blur := TBlurFilter.CreateGaussian(8.0);
  Shadow := TDropShadowFilter.Create(4.0, 4.0, 10.0, RGBA(0, 0, 0, 180));
  Pipeline := Shadow.Compose(Blur);
  try
    ResultImg := Pipeline.Apply(SourceImage);
  finally
    Pipeline := nil;
  end;
end;
```

---

## 7. Vector Path & Boolean Operations

`Floria.Path.Ops` provides high-level `TFloriaPath`:
- **Path Operations**: `Union`, `Difference`, `Intersect`, `XorOp`.
- **Contour Offsetting**: `Inflate` with Miter, Round, Bevel joins and Butt, Square, Round caps.
- **Simplification**: Douglas-Peucker contour reduction.
- **Bézier Curves**: Adaptive de Casteljau quadratic and cubic curves with chord error tolerance.

The geometry types (`TPointD`, `TRectD`, `TPathD`, `TPathsD`, `TFillRule`) live
in `Floria.Geometry`, not in the clipping engine.

### Clipping backend

`Floria.Path.Ops` delegates boolean and offset work to
`Floria.Path.Engine`. A backend registers itself at unit initialization;
`Floria.Path.Engine.Native` is the implementation. `Path.Ops` links the backend
from its implementation section, so callers do not inherit a dependency on a
specific unit.

The backend is `Floria.Path.Engine.Native`, which implements boolean
operations, offsetting, and simplification first-party. There is no vendored
clipping library.

Offsetting builds raw offset geometry (edge normals plus per-corner join
geometry), then unions it to remove the self-overlaps that appear wherever the
offset distance exceeds the local feature size. Open paths are stroked by
walking one side out, adding an end cap, walking back, and adding a start cap.

Deflate collapse is detected geometrically: a valid deflated contour must stay
at least `|delta|` from the original boundary, so a contour that folds through
itself is dropped rather than left as a spurious island.

Boolean work is a planar arrangement: inputs are snapped to an integer grid,
edges are split at every intersection via a `MinY`-sorted pairwise sweep
broadphase (`SplitAllSegments`), each piece is classified using the indexed
Y-bucket winding solver (`BuildYIndex`), and the surviving boundary is chained
into contours. Classification samples the original contours, so winding stays
exact regardless of how edges were split.

- `FloriaPathEngine()` returns the active backend and raises
  `EPathEngineError` if none is registered.
- `SetFloriaPathEngine(Engine, Owns)` swaps the backend; `UseFloriaPathEngine(Name)`
  selects a registered one.
- Inputs are never modified and every result is caller-owned.
- The registry is single-threaded — swap backends before spawning workers.

This seam exists so the clipping implementation can be replaced without
touching callers, and so two implementations can be compared against each other
during migration.

---

## 8. Retained Display Lists & Tile Caching

- **`TFloriaPicture` & `TFloriaPictureRecorder`**: Record drawing commands into a retained serializable display list with 2D affine transforms and spatial culling.
- **Analytical Clip Chains (`Floria.DisplayList.Clip`)**: Rounded-rect clip stacks evaluated analytically via SDF in uniforms, bypassing offscreen FBO allocation.
- **2D R-Tree Spatial Index (`Floria.DisplayList.Spatial`)**: Logarithmic viewport culling and damage query times.
- **Tile Cache (`Floria.DisplayList.Cache`)**: 2D tile grid with dirty region invalidation and single-pass viewport tile resolution for retained panning and scrolling.

---

## 9. Hardware-Accelerated GPU Canvas (`Floria.Canvas.GL`)

`Floria.Canvas.GL` provides polymorphic hardware acceleration matching the software canvas:
- Native X11 EGL 1.4/1.5 context management and VSync synchronization.
- Instanced quad batching (`TFloriaRenderBatch`) and dynamic skyline texture atlas (`TFloriaGPUAtlas`).
- AOT precompiled GLSL shaders with SDF rounded rectangles, borders, box shadows, and linear gradients.
- Native stroke tessellation with AA boundary skirts and ear-clipping triangulation.
- Affine transform state applied to shapes, paths, images, clips, and text positions.
- SVG rendering uses a CPU fallback: `DrawSVG`/`DrawSVGScaled`/`DrawSVGFile`/`DrawSVGString` rasterize the document through `TFloriaSVGRenderer` and upload it as a texture.

Current GPU limitations (documented so callers are not surprised):
- Paragraph playback (`OnDrawParagraph`) raises `EFloriaNotSupported`; use `TFloriaCanvasCPU` or draw paragraph runs as text operations.
- Layer compositing (`SaveLayer`/`RestoreLayer`) raises `EFloriaNotSupported` until the offscreen FBO path is implemented.
- Arbitrary affine rotation of rounded rectangles and glyph quads is approximated by transforming their bounding rectangles; translation and scaling are exact.
