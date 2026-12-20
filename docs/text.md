# Floria.Unicode.BiDi, Pure Font Engine & Floria.Text.HarfBuzz — Text Layout & Shaping Subsystem

## 1. Overview & Architecture

The text subsystem in `florialib` provides internationalized text layout, glyph rasterization, and OpenType glyph shaping:
- **`Floria.Unicode.BiDi`**: Pure Pascal implementation of the Unicode Bidirectional Algorithm (**UAX #9**).
- **`Floria.Font.*`**: Pure Object Pascal sfnt/TrueType/CFF font engine, analytic glyph rasterizer, and color bitmap parser with no FreeType dependency.
- **`Floria.Text.HarfBuzz`**: Dynamic binding and shaper engine powered by **HarfBuzz** (`libharfbuzz.so.0`), with zero hard binary dependencies and automatic fallback.

```
                      UTF-8 Input String ("Hello مرحبا 123")
                                   │
                                   ▼
             ┌───────────────────────────────────────────┐
             │       Floria.Unicode.BiDi (Pure Pascal)   │
             │   - Unicode Bidi_Class lookup (ranges)    │
             │   - Paragraph direction detection (P1-P3) │
             │   - Weak & neutral resolution (W1-W7, N)  │
             │   - Bracket mirroring (Bidi_Mirrored)     │
             │   - Reorders into unidirectional visual   │
             │     runs: [Run0: LTR], [Run1: RTL], ...   │
             └───────────────────────────────────────────┘
                                   │
                                   ▼
             ┌───────────────────────────────────────────┐
             │            Floria.Text.HarfBuzz           │
             │   - Dynamic dlopen of libharfbuzz.so.0    │
             │   - Pure Pascal Fallback if not found     │
             │   - Shapes each run with font + direction │
             │     (HB_DIRECTION_LTR / HB_DIRECTION_RTL) │
             │   - Outputs: Glyph IDs, advances, offsets │
             └───────────────────────────────────────────┘
                                   │
                                   ▼
             ┌───────────────────────────────────────────┐
             │         Canvas Rendering & Metrics        │
             │   Blits shaped glyphs with font cache     │
             └───────────────────────────────────────────┘
```

---

## 2. Unicode Bidirectional Engine (`Floria.Unicode.BiDi`)

### 2.1 Capabilities
- Full classification for all 23 Unicode `Bidi_Class` types:
  - Strong: `fbcL` (LTR), `fbcR` (RTL / Hebrew), `fbcAL` (Arabic Letter)
  - Weak: `fbcEN`, `fbcES`, `fbcET`, `fbcAN`, `fbcCS`, `fbcNSM`, `fbcBN`
  - Neutral / Isolates: `fbcB`, `fbcS`, `fbcWS`, `fbcON`, `fbcLRE`, `fbcRLE`, `fbcPDF`, etc.
- Implements UAX #9 resolution rules:
  - **P1–P3**: Paragraph base embedding level (`fbbAuto`, `fbbLTR`, `fbbRTL`).
  - **W1–W7**: Weak type resolution (numbers, non-spacing marks, separators).
  - **N0–N2**: Neutral and bracket pairing resolution.
  - **I1–I2**: Implicit level resolution.
  - **L1–L2**: Visual run ordering.
- **RTL Character Mirroring**: Automatically mirrors glyphs in RTL contexts (e.g. `(` ↔ `)`, `[` ↔ `]`, `<` ↔ `>`).
- **RTL Fast Detection**: `TFloriaBiDi.HasRTL(text)` to avoid BiDi overhead for purely LTR strings.

### 2.2 Visual Runs vs. Visual String
The engine supports two distinct outputs depending on your rendering pipeline:

1. **`GetVisualRuns(text, baseDir)`**:
   Returns an array of `TFloriaBiDiRun` ordered from left to right on screen.
   **Crucial Invariant**: The characters *inside* each run remain in **logical reading order**. This allows OpenType shaping engines like HarfBuzz to compute contextual cursive joining (initial, medial, final, isolated forms) and ligatures correctly.
2. **`ReorderToVisualString(text, baseDir)`**:
   Reorders text visually and **reverses** code points in RTL runs with bracket mirroring. Used for plain fallback output (consoles, simple canvas without a shaping engine).

---

## 3. Dynamic HarfBuzz Text Shaping (`Floria.Text.HarfBuzz`)

### 3.1 Zero Hard Binary Dependencies
`Floria.Text.HarfBuzz` uses [`Floria.DynLib`](../core/src/main/pascal/floria.dynlib.pas) to load `libharfbuzz.so.0` on Linux at runtime:
- If HarfBuzz is installed on the host system: full OpenType layout is enabled (`GSUB` ligatures, `GPOS` kerning, Arabic cursive joining, Indic conjuncts, Thai mark positioning).
- If HarfBuzz is absent: the unit falls back to `FallbackSimpleShape` (1:1 character-to-advance mapping) without crashes or missing library errors.

### 3.2 High-Level API

```pascal
uses
  Floria.Font, Floria.Unicode.BiDi, Floria.Text.HarfBuzz;

var
  Fnt: TFloriaFont;
  Run: TFloriaShapedRun;
  TotalWidth: Float64;
begin
  Fnt := FloriaFontManager().GetFont('Sans-12');

  // Shape mixed bidirectional text
  Run := FloriaShapeText(Fnt, 'Hello مرحبا 123');

  // Compute exact pixel width from shaped glyph advances
  TotalWidth := FloriaShapedRunWidth(Run);
  WriteLn('Text width: ', TotalWidth:0:2, ' px');
end;
```

---

## 4. Shaped Glyph Structure

Each shaped glyph contains device-pixel-ready positioning:

```pascal
type
  TFloriaShapedGlyph = record
    GlyphIndex : UInt32;  // Font glyph index for rendering
    Cluster    : UInt32;  // Source character byte index
    XAdvance   : Float64; // Horizontal advance (px)
    YAdvance   : Float64; // Vertical advance (px)
    XOffset    : Float64; // Horizontal placement offset (px)
    YOffset    : Float64; // Vertical placement offset (px)
  end;
  TFloriaShapedRun = array of TFloriaShapedGlyph;
```

---

## 5. Rich Paragraph Layout Engine (`Floria.Text.Paragraph`)

`Floria.Text.Paragraph` provides multi-style, internationalized rich text paragraph layout decoupled from individual GUI widgets:

### 5.1 Multi-Style Span Builder

```pascal
uses
  Floria.Text.Paragraph;

var
  Builder: TFloriaParagraphBuilder;
  Paragraph: TFloriaParagraph;
begin
  Builder := TFloriaParagraphBuilder.Create();
  try
    // Outer paragraph configuration
    Builder.Style.Alignment := ftaLeft;
    Builder.Style.MaxLines := 3;
    Builder.Style.Overflow := ftoEllipsis;

    // Rich span building
    Builder.PushStyle(TFloriaTextStyle.Create('Sans', 14.0, [fsBold], RGBA(30, 41, 59, 255)));
    Builder.AddText('Important: ');
    Builder.PopStyle();

    Builder.PushStyle(TFloriaTextStyle.Create('Sans', 14.0, [], RGBA(71, 85, 105, 255)));
    Builder.AddText('Floria Toolkit features international typography and UAX #14 line breaking.');
    Builder.PopStyle();

    Paragraph := Builder.Build();
  finally
    Builder := nil;
  end;

  try
    // Layout to desired width constraint
    Paragraph.Layout(300.0);

    // Direct canvas painting
    Paragraph.Paint(Canvas, 20.0, 40.0);
  finally
    Paragraph := nil;
  end;
end;
```

### 5.2 Core Capabilities
- **Unicode Line Breaking (UAX #14)**: Multilingual line breaking, whitespace wrapping, CJK ideographs/Kana/Hangul boundary breaks, Kinsoku Shori punctuation rules, and soft hyphens.
- **Vertical Baseline Alignment**: True typographic baseline alignment calculating ascents and descents across mixed font sizes and inline elements on identical lines.
- **Inline Placeholders**: Support for embedded badges/chips (`AddPlaceholder`) with custom dimensions and baseline/middle/top alignment.
- **Hit-Testing & Selection**:
  - `GetPositionForOffset(X, Y)`: Returns precise text cluster index for caret placement.
  - `GetRectsForRange(Start, End)`: Generates contiguous multi-line bounding rectangles for mouse-drag selection highlighting.
- **Color Emoji**: `Floria.Text.Emoji` parses CBDT/CBLC PNG color-bitmap strikes from system emoji fonts through the pure Object Pascal SFNT and PNG decoders, caches downscaled BGRA images, and exposes `TFloriaEmojiEngine` / `FloriaEmojiEngine()` for measurement and alpha-blended rendering.

---

## 5.3 Pure Object Pascal Font Engine (`Floria.Font.*`)

The font pipeline no longer loads `libfreetype`; all parsing, outline extraction, metrics, and grayscale rasterization are first-party Blaise/Object Pascal code:

| Unit | Responsibility |
|---|---|
| `Floria.Font.Outline` | Shared glyph path commands (`TFloriaFontPath`) and decomposed outline API (`TFloriaGlyphOutline`). |
| `Floria.Font.SFNT` | TTF/OTF/TTC container parser, `cmap` formats 0/4/6/12, `hmtx`/`kern`, TrueType `glyf`/`loca` simple and composite outlines, and CBDT/CBLC color bitmap table lookup. |
| `Floria.Font.CFF` | CFF 1 INDEX/DICT parser and Type 2 charstring interpreter for name-keyed and CID-keyed OpenType fonts (including `FDArray`/`FDSelect`, global/local subroutines, hint masks, and flex operators). |
| `Floria.Font.Raster` | 24.8 fixed-point analytic edge-cell glyph rasterizer with quadratic/cubic Bezier flattening and 256-level coverage output. |
| `Floria.Font.Engine` | Pixel-size scaling, gamma lookup tables, glyph cache, kerning, and outline construction (`TFloriaFontEngine`, with `TFloriaFreeTypeFont` kept as an alias). |
| `Floria.Font` | Font manager, fontconfig path resolution, DPI scaling, fallback chains, BiDi-aware text layout cache, and system font access. |
| `Floria.Font.FreeType` | Source-compatibility facade forwarding the old unit/type names to `Floria.Font.Engine`; it contains no dynamic library loading. |

Supported font inputs include static and variable TrueType (`glyf`/`loca`, default master), OpenType CFF/Type 2 (including CID-keyed TTC collections), and CBDT/CBLC color emoji fonts. `Floria.Image.PNG` supports the indexed 4-bit/8-bit PNG strikes used by Noto Color Emoji.

---

## 6. File & Unit Conventions

| Unit | Filename | Description |
|---|---|---|
| `Floria.Font.*` | `floria.font.*.pas` | Pure Object Pascal sfnt/TrueType/CFF parser, analytic glyph rasterizer, glyph cache, font manager, and colored emoji support |
| `Floria.Text.HarfBuzz` | `floria.text.harfbuzz.pas` | Dynamic HarfBuzz shaper |
| `Floria.Text.Paragraph` | `floria.text.paragraph.pas` | Rich paragraph layout & UAX #14 line breaker |
| `Floria.Text.Emoji` | `floria.text.emoji.pas` | Color emoji font discovery, cache, and BGRA rendering |
| `Floria.Font.Engine.Test` | `floria.font.engine.test.pas` | Font parser, outline, CFF, variable font, kerning, and color bitmap tests |
| `Floria.Unicode.BiDi.Test` | `floria.unicode.bidi.test.pas` | BiDi unit tests |
| `Floria.Text.HarfBuzz.Test` | `floria.text.harfbuzz.test.pas` | HarfBuzz shaper unit tests |
| `Floria.Text.Paragraph.Test` | `floria.text.paragraph.test.pas` | Paragraph engine unit tests |
