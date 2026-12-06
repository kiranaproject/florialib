unit Floria.Blend;

// Floria.Blend
// ============
// Core 32-bit BGRA pixel type and backend-agnostic 29-mode W3C/Skia blend
// contract shared across Core, ColorSpace, Image, Raster, Canvas, and GPU.

{$mode objfpc}{$H+}
{$modeswitch advancedrecords}

interface

type
  // 32-bit BGRA pixel (native XCB / compositor visual format in little-endian)
  TBgraPixel = packed record
    B : Byte;
    G : Byte;
    R : Byte;
    A : Byte;
    class function Create(const AR, AG, AB: Byte; const AA: Byte = 255): TBgraPixel; static;
  end;
  PBgraPixel = ^TBgraPixel;

  TBlendPixel = TBgraPixel;
  PBlendPixel = PBgraPixel;

  // Complete enumeration of all 29 standard blend modes (Skia & W3C Level 1).
  // Modes 0-13: Porter-Duff compositing operators & arithmetic blend modes.
  // Modes 14-24: Separable blend modes (Multiply, Screen, etc.).
  // Modes 25-28: Non-separable HSL blend modes (Hue, Saturation, Color, Luminosity).
  TFloriaBlendMode = (
    // Porter-Duff compositing operators
    fbmClear,        // 0  - Clear destination
    fbmSrc,          // 1  - Replace with source
    fbmDst,          // 2  - Keep destination (no-op)
    fbmSrcOver,      // 3  - Source over destination (default alpha compositing)
    fbmDstOver,      // 4  - Destination over source
    fbmSrcIn,        // 5  - Source within destination
    fbmDstIn,        // 6  - Destination within source
    fbmSrcOut,       // 7  - Source outside destination
    fbmDstOut,       // 8  - Destination outside source
    fbmSrcATop,      // 9  - Source atop destination
    fbmDstATop,      // 10 - Destination atop source
    fbmXor,          // 11 - Exclusive or
    fbmPlus,         // 12 - Additive blending (S + D)
    fbmModulate,     // 13 - Component-wise multiply (S * D)

    // Separable blend modes (per-channel, independent R/G/B processing)
    fbmMultiply,     // 14 - Darkens: Cs * Cd
    fbmScreen,       // 15 - Lightens: Cs + Cd - Cs * Cd
    fbmOverlay,      // 16 - Combines Multiply and Screen
    fbmDarken,       // 17 - Min(Cs, Cd)
    fbmLighten,      // 18 - Max(Cs, Cd)
    fbmColorDodge,   // 19 - Brightens destination to reflect source
    fbmColorBurn,    // 20 - Darkens destination to reflect source
    fbmHardLight,    // 21 - Combines Multiply and Screen (source determines)
    fbmSoftLight,    // 22 - Gentle version of HardLight
    fbmDifference,   // 23 - |Cs - Cd|
    fbmExclusion,    // 24 - Lower contrast Difference

    // Non-separable blend modes (HSL-based, process R/G/B together)
    fbmHue,          // 25 - Hue from source, saturation+luminosity from dest
    fbmSaturation,   // 26 - Saturation from source, hue+luminosity from dest
    fbmColor,        // 27 - Hue+saturation from source, luminosity from dest
    fbmLuminosity    // 28 - Luminosity from source, hue+saturation from dest
  );

// Convert blend mode to human-readable name
function FloriaBlendModeName(AMode: TFloriaBlendMode): string;

implementation

class function TBgraPixel.Create(const AR, AG, AB: Byte; const AA: Byte = 255): TBgraPixel;
begin
  Result.B := AB;
  Result.G := AG;
  Result.R := AR;
  Result.A := AA;
end;

function FloriaBlendModeName(AMode: TFloriaBlendMode): string;
const
  Names: array[TFloriaBlendMode] of string = (
    'Clear', 'Src', 'Dst', 'SrcOver', 'DstOver',
    'SrcIn', 'DstIn', 'SrcOut', 'DstOut',
    'SrcATop', 'DstATop', 'Xor', 'Plus', 'Modulate',
    'Multiply', 'Screen', 'Overlay', 'Darken', 'Lighten',
    'ColorDodge', 'ColorBurn', 'HardLight', 'SoftLight',
    'Difference', 'Exclusion',
    'Hue', 'Saturation', 'Color', 'Luminosity'
  );
begin
  Result := Names[AMode];
end;

end.
