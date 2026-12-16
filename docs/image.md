# Floria.Image — Independent Image Subsystem Specification

## 1. Overview & Motivation

`Floria.Image` provides a lightweight, pure Object Pascal image model and format reader/writer subsystem designed to eliminate dependency on the Free Component Library's `fcl-image` (`FPImage`, `fpreadpng`, `fpwritepng`, `fpreadjpeg`, `fpreadbmp`). 

This architecture targets **Blaise** and ensures that `florialib` and downstream toolkits (such as `floria-toolkit`) decode, encode, and manipulate raster images without heavyweight framework dependencies or external C shared libraries (aside from optional dynamic `libwebp` binding where used).

```
                    ┌───────────────────────────────────────────────┐
                    │               Floria.Image.Core               │
                    │  • TFloriaImage raster buffer (BGRA32)        │
                    │  • Pixel access, stride, scanlines, scaling   │
                    │  • Extensible Reader / Writer Codec Registry  │
                    └───────┬───────────────┬───────────────┬───────┘
                            │               │               │
             ┌──────────────┴───┐    ┌──────┴────────┐    ┌─┴────────────────┐
             ▼                  ▼    ▼               ▼    ▼                  ▼
    ┌─────────────────┐ ┌─────────────────┐ ┌─────────────────┐ ┌─────────────────┐
    │ Floria.Image.BMP│ │ Floria.Image.PNG│ │Floria.Image.JPEG│ │ Future Codecs │
    │ • 24/32-bit BGR │ │ • IHDR, IDAT    │ │ • Baseline DCT  │ │ (QOI, TGA, etc.)│
    │ • Top/bottom-up │ │ • Zlib/Deflate  │ │ • Huffman, IDCT │ │                 │
    │ • Reader/Writer │ │ • 5 Scanline Fltrs│ • YCbCr->RGB    │ │                 │
    │                 │ │ • Reader/Writer │ │ • Reader        │ │                 │
    └─────────────────┘ └─────────────────┘ └─────────────────┘ └─────────────────┘
```

---

## 2. Unit Architecture

| Unit | Role | Key Classes / Types |
|---|---|---|
| [`Floria.Image.Core`](../image/src/main/pascal/floria.image.core.pas) | Core raster buffer, color types, scaling, and codec registry | `TFloriaImage`, `TBgraPixel`, `TRgbaPixel`, `TFloriaPixelFormat`, `TFloriaImageReader`, `TFloriaImageWriter` |
| [`Floria.Image.BMP`](../image/src/main/pascal/floria.image.bmp.pas) | Pure Pascal BMP encoder and decoder | `TFloriaBMPReader`, `TFloriaBMPWriter` |
| [`Floria.Image.PNG`](../image/src/main/pascal/floria.image.png.pas) | Pure Pascal PNG encoder and decoder (with pure Pascal Deflate/Inflate) | `TFloriaPNGReader`, `TFloriaPNGWriter` |
| [`Floria.Image.JPEG`](../image/src/main/pascal/floria.image.jpeg.pas) | Pure Pascal baseline JPEG decoder | `TFloriaJPEGReader` |
| [`Floria.Image.GIF`](../image/src/main/pascal/floria.image.gif.pas) | Pure Pascal animated/indexed GIF decoder and encoder | `TFloriaGIFReader`, `TFloriaGIFWriter` |
| [`Floria.Image.WebP`](../image/src/main/pascal/floria.image.webp.pas) | WebP decoder and encoder facade | `TFloriaWebPReader`, `TFloriaWebPWriter` |
| [`Floria.Image.Blur`](../image/src/main/pascal/floria.image.blur.pas) | Downsampled multi-pass blur with rounded-rect clipping | `FloriaFastBlurRoundedRect` |

---

## 3. Data Structures & Memory Layout

### Native Scanline Surface Layout
`TFloriaImage` stores pixel data natively in **32-bit BGRA format** (little-endian: Blue at byte 0, Green at byte 1, Red at byte 2, Alpha at byte 3):
- Matches `XCB_RENDER_PICT_FORMAT_ARGB32` in little-endian order.
- Direct zero-copy compatibility with `TFloriaRasterBuffer` (`Floria.Canvas.CPU` / `Floria.Raster.Scanline`).
- Direct zero-copy compatibility with Cairo (`CAIRO_FORMAT_ARGB32`).

### Color Records
```pascal
type
  TBgraPixel = packed record
    B, G, R, A: Byte;
  end;
  PBgraPixel = ^TBgraPixel;

  TRgbaPixel = packed record
    R, G, B, A: Byte;
  end;
  PRgbaPixel = ^TRgbaPixel;
```

---

## 4. `TFloriaImage` API

### Constructors & Destructor
- `constructor Create();`
- `constructor Create(const AWidth, AHeight: Int32; const AFormat: TFloriaPixelFormat = fpfBGRA32);`
- `constructor CreateFromFile(const AFileName: string);`
- `constructor CreateFromStream(AStream: TInputStream);`
- `constructor CreateFromMemory(const AData: Pointer; const ASize: Int32);`
- `destructor Destroy(); override;`

### Pixel Manipulation & Blitting
- `function GetPixel(const X, Y: Int32): TBgraPixel;` / `procedure SetPixel(const X, Y: Int32; const AValue: TBgraPixel);`
- `property Scanline[const Y: Int32]: Pointer read GetScanline;`
- `procedure Clear(const R, G, B: Byte; const A: Byte = 255);`
- `function Clone(): TFloriaImage;`
- `function CreateScaled(const NewW, NewH: Int32; const ABilinear: Boolean = True): TFloriaImage;`
- `procedure CopyFrom(ASource: TFloriaImage; const SrcX, SrcY, DstX, DstY, W, H: Int32);`

### Input / Output
- `procedure LoadFromFile(const AFileName: string);`
- `procedure LoadFromStream(AStream: TInputStream);`
- `procedure LoadFromMemory(const AData: Pointer; const ASize: Int32);`
- `procedure SaveToFile(const AFileName: string; const AFormat: TFloriaImageFormat = fifUnknown);`
- `procedure SaveToStream(AStream: TOutputStream; const AFormat: TFloriaImageFormat);`

---

## 5. Codec Registry & Auto-Detection

The registry identifies image formats automatically by inspecting initial magic bytes:
- **BMP**: Header starting with ASCII `'B'`, `'M'` (`$42, $4D`).
- **PNG**: 8-byte signature (`$89, $50, $4E, $47, $0D, $0A, $1A, $0A`).
- **JPEG**: Start-of-Image marker (`$FF, $D8, $FF`).

```pascal
type
  TFloriaImageReaderClass = class of TFloriaImageReader;
  TFloriaImageWriterClass = class of TFloriaImageWriter;

procedure RegisterImageReader(const AReaderClass: TFloriaImageReaderClass);
procedure RegisterImageWriter(const AFormat: TFloriaImageFormat; const AWriterClass: TFloriaImageWriterClass);
function DetectImageFormat(AStream: TInputStream): TFloriaImageFormat;
```

---

## 6. Testing & Quality Assurance

The test suites in `image/src/test/pascal/floria.image.test.pas` and `floria.image.blur.test.pas` verify:
1. Raster buffer memory allocation, stride alignment, pixel getters and setters.
2. Bilinear/box scaling algorithm (`CreateScaled`).
3. Format auto-detection on synthetic header data.
4. End-to-end BMP round-trip encoding and decoding (RGB24, RGBA32, bottom-up and top-down).
5. End-to-end PNG round-trip encoding and decoding with alpha channel.
6. Baseline JPEG decoding of SOI, DQT, DHT, SOF0, SOS markers, IDCT, and YCbCr conversion.
7. Error recovery and graceful failure on truncated or malformed streams.
