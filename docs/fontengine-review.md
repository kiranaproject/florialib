# Pure Object Pascal Font Engine Code Review

## Scope

This document records the code review findings for the working-tree pure Object Pascal font engine implementation replacing the dynamic `libfreetype` binding:

- `text/src/main/pascal/floria.font.outline.pas`
- `text/src/main/pascal/floria.font.sfnt.pas`
- `text/src/main/pascal/floria.font.cff.pas`
- `text/src/main/pascal/floria.font.raster.pas`
- `text/src/main/pascal/floria.font.engine.pas`
- `text/src/main/pascal/floria.font.freetype.pas`
- `text/src/main/pascal/floria.font.pas`
- `text/src/main/pascal/floria.text.emoji.pas`
- `text/src/test/pascal/floria.font.engine.test.pas`
- `image/src/main/pascal/floria.image.png.pas`
- `canvas/src/main/pascal/floria.canvas.cpu.pas`

## Verification Baseline

- `python3 scripts/check-repo.py`: passed (145 library units).
- `pasbuild test -m floria-toolkit --compiler ~/.local/bin/blaise`: all 11 modules (`floria-bindings` through `floria-toolkit`) compiled and passed (892 tests total, including 36 in `floria-text` and 26 in `floria-image`).

The test suite passes because the current tests do not exercise the defective code paths listed below.

---

## High-Severity Issues

### 1. CFF `FDSelect` Format 3 and Format 0 parsing errors

- **Location**: `text/src/main/pascal/floria.font.cff.pas:518-556`
- **Format 3 defect** (`lines 534-555`): The first loop assigns `First := ReadU16(P + I * 3)` into a single scalar variable, overwriting it on every iteration so `First` holds only the start glyph of the last range. The second loop iterates `for J := First to NextFirst - 1` using that stale `First`, which is greater than `NextFirst` for ranges `0..Count - 2`. Nearly all glyphs remain mapped to `FD 0`.
  - Observed on `/usr/share/fonts/opentype/noto/NotoSansCJK-Regular.ttc` (118 Format 3 ranges): `First` ends at `65531`. `U+65E5` (`gid 20220`) belongs to `FD 12` (28,516 local subroutines) but resolves to `FD 0` (3 local subroutines). Out of the first 500 glyphs in `FD 12`, 88 call `callsubr` (operator 10) and either invoke the wrong subroutine or drop contour segments.
- **Format 0 defect** (`lines 523-533`): Per the Adobe CFF specification (Section 14.1), Format 0 consists of a 1-byte `format` followed directly by `fds[nGlyphs]` where `nGlyphs` is taken from the CharStrings INDEX count. Reading a 2-byte `Count := ReadU16(P + 1)` and starting `fds` at `P + 3` shifts every glyph's FD assignment by two bytes and misinterprets the first two FD bytes as a count.
- **Recommended fix**: In Format 3, read `First := ReadU16(P + I * 3)` inside the assignment loop (or store range start values in an array) and bounds-check `P + 3 + Count * 3 + 2 <= FBase + FSize`. In Format 0, read `FFDSelect[I] := ReadU8(P + 1 + I)` for `0..FCharStrings.Count - 1` with bounds validation.

### 2. CFF `rlinecurve` (operator 25) drops the trailing cubic curve

- **Location**: `text/src/main/pascal/floria.font.cff.pas:808-820`
- **Defect**: The line segment loop uses `while (ATop - I) >= 6 do`, consuming the final 6 cubic-curve operands as three `EmitLine` calls until fewer than 6 operands remain. The subsequent `if I + 5 < ATop then EmitCurve(...)` is unreachable.
  - Observed on `/usr/share/fonts/opentype/noto/NotoSansCJK-Regular.ttc`: 203 of the first 2,000 glyphs use operator 25.
- **Recommended fix**: Change the line loop condition to `while (ATop - I) > 6 do` (equivalently `while (ATop - I) >= 8 do`) so the final 6 operands remain for `EmitCurve`.

### 3. CFF Type 2 charstring operator specification and bounds errors

- **Location**: `text/src/main/pascal/floria.font.cff.pas`
- **`put` (`1220`, lines 997-1003)**: The Type 2 specification defines `val i put` (index `i` is on top of the stack, `val` is below it). The implementation pops `VFloat` first and `I` second, reversing value and index.
- **`ifelse` (`1222`, lines 1012-1019)**: The Type 2 specification defines `s1 s2 v1 v2 ifelse` (returns `s1` if `v1 <= v2`, else `s2`). The implementation pops `VFloat` (`v2`), `I` (`v1`), `V` (`s2`), `J` (`s1`), then evaluates `if V <= I` (`s2 <= v1`) and truncates floating-point operands via `Round()`.
- **`endchar` inside subroutines (`14`, lines 944-952)**: Calling `Exit` inside a nested `callsubr`/`callgsubr` frame (`ADepth > 0`) only returns to the caller subroutine instead of terminating charstring execution, allowing trailing bytes after the call site to execute.
- **`sqrt` (`1226`, line 1028)**: `Sqrt(PopVal())` does not guard against negative inputs.
- **`vmoveto`/`hmoveto`/`rmoveto` (`4`, `22`, `21`, lines 725-743)**: No check that `ATop >= 1` (or `>= 2` for `rmoveto`) before indexing `AStack[ATop - 1]` / `AStack[ATop - 2]`.
- **`hflex`/`flex`/`hflex1`/`flex1` (`1234-1237`, lines 1068-1103)**: No check that `ATop` has enough operands (7, 13, 9, 11 respectively) before reading `AStack[0..11]`. In `flex1`, `dy` and `dx` sums are rounded to `Int32` (`N := Round(...)`, `-Round(VFloat)`), discarding fractional coordinates.
- **Per-FD `FontMatrix` ignored (`lines 499-516`)**: CID-keyed CFF fonts can specify a `FontMatrix` (`12 7`) inside individual `FDArray` dicts that multiplies with the Top DICT `FontMatrix`. `Load` only extracts operator `18` (`Private`) from `FDArray` dicts.
- **Implicit subpath close (`EmitMove`, lines 579-584)**: `EmitMove` does not call `ClosePolygon()` on a previously open contour. While `Floria.Font.Raster` closes subpaths implicitly on `fpcMoveTo`, consumers reading `TFloriaFontPath` directly do not receive `fpcClose` between CFF contours.
- **Recommended fix**: Fix stack pop order and float preservation in `put`, `ifelse`, and `flex1`; add `Ended: Boolean` to `TExecState` so `endchar` terminates all recursion frames; validate `ATop` before indexed stack reads; guard `Sqrt` for negative inputs; support per-FD `FontMatrix`; emit `ClosePolygon()` before subsequent `MoveTo` calls.

### 4. TrueType composite glyph 2x2 matrix transposition and point-matching offset handling

- **Location**: `text/src/main/pascal/floria.font.sfnt.pas:857-881`
- **Matrix transposition (`lines 857-864`)**: In OpenType `glyf` composite records, `WE_HAVE_A_TWO_BY_TWO` stores four `F2DOT14` words in the order `xscale`, `scale01`, `scale10`, `yscale`, corresponding to:
  - `x' = xscale * x + scale10 * y`
  - `y' = scale01 * x + yscale * y`
  Lines 860-861 read `scale01` into `MC` (used for `x'`) and `scale10` into `MB` (used for `y'`), transposing the off-diagonal terms and inverting shear/rotation direction.
- **Point-matching flag (`lines 866-881`)**: When `ARGS_ARE_XY_VALUES` is clear, `XArg` and `YArg` are unsigned point indices (parent point index and component point index) rather than signed XY offsets. Treating them as signed XY translations shifts components by arbitrary design-unit offsets.
- **Malformed contour monotonicity (`lines 740-813`)**: In `ParseSimpleGlyph`, if `EndPts[J] < ContourStart`, `Count <= 0` skips contour emission, but line 812 still assigns `ContourStart := ContourEnd + 1`, moving `ContourStart` backwards.
- **Recommended fix**: Swap `MB` (`P + 2`) and `MC` (`P + 4`) in `WE_HAVE_A_TWO_BY_TWO`. When `ARGS_ARE_XY_VALUES` is clear, implement point-index matching or fall back to `DX := 0; DY := 0` instead of translating by point indices. Guard `ContourEnd >= ContourStart` before updating `ContourStart`.

### 5. PNG `tRNS` transparency key mismatch for sub-byte and 16-bit images

- **Location**: `image/src/main/pascal/floria.image.png.pas:174-185, 243-282`
- **Sub-byte grayscale `tRNS` (`lines 246-252`)**: Per PNG specification Section 11.3.2.1, the `tRNS` gray sample for color type 0 is stored unscaled in `[0, 2^BitDepth - 1]`. Line 248 scales `Sample := (Sample * 255) div MaxSample` before comparing `Sample = Byte(TrnsGray)` on line 252, breaking transparency detection for 1-, 2-, and 4-bit grayscale PNGs.
- **16-bit `tRNS` (`lines 252, 277-279`)**: For 16-bit color types 0 and 2, pixel decoding retains the high byte (`CurrentRow[X * 2]` / `CurrentRow[X * 6 + 0/2/4]`), whereas `Byte(TrnsGray)` and `Byte(TrnsR/G/B)` compare against the low 8 bits of the 16-bit `UInt16` key rather than the full 16-bit sample or high byte (`shr 8`).
- **Unvalidated `BitDepth` (`line 190`)**: Only `BitDepth = 0` is rejected. Invalid values (such as 3 or 24) can produce negative `BitShift` or out-of-bounds `CurrentRow` indexing in `SampleAt`.
- **Recommended fix**: Validate `(BitDepth in [1, 2, 4, 8, 16])` against legal combinations with `ColorType`. Compare `tRNS` against the raw unscaled sample (full 16-bit value for `BitDepth = 16`, raw `Sample` for `BitDepth < 8`) before scaling to 8-bit BGRA.

---

## Medium-Severity Issues

### 6. `CBDT`/`CBLC` metric signedness, format 19, and strike selection

- **Location**: `text/src/main/pascal/floria.font.sfnt.pas:951-1048`
- **Signed advance**: `bigGlyphMetrics.horiAdvance` (Format 18, line 1036) and `CBLC` Index Subtable Format 2 `horiAdvance` (line 997) are `uint8` in OpenType, not `int8`. Using `ReadI8` yields negative advances for widths above 127 pixels.
- **Format 19 omitted**: `CBLC` Index Subtable Format 2 (constant metrics + fixed image size) is parsed on lines 992-1000, but `CBDT` Image Format 19 (which pairs with Format 2/5 by storing only `uint32 dataLen` + PNG payload) is rejected by the `else Continue` branch on line 1041.
- **Format 4 length and bounds**: Lines 1003-1015 do not clamp `PairsCount` against file size and do not read `Rel1` from the `(K + 1)` entry (`numGlyphs + 1` records exist in Format 4), leaving `ADataLen := 0` and falling back to the remainder of the file.
- **Strike selection**: `GetColorBitmapData` always selects the first strike containing `AGlyphIndex` rather than accepting a target pixel height to pick the nearest strike in multi-strike fonts.

### 7. Duplicate glyph path extraction when `WithOutline = True`

- **Location**: `text/src/main/pascal/floria.font.engine.pas:322-327`
- **Defect**: `RasterizeGlyph` extracts the glyph into `Path` via `FFace.GetGlyphPath(GIdx, Path)`, then calls `BuildOutline(GIdx)` which allocates a second `TFloriaFontPath` and runs `FFace.GetGlyphPath(GIdx, Path)` a second time.
- **Recommended fix**: Factor outline conversion into `BuildOutlineFromPath(const APath: TFloriaFontPath): TFloriaGlyphOutline` and reuse the already-populated `Path`.

### 8. Per-glyph rasterizer allocation and edge-case clipping in `Floria.Font.Raster`

- **Location**: `text/src/main/pascal/floria.font.raster.pas:208-230, 413-444, 653-672`
- **Allocation churn**: `FloriaRasterizeGlyphPath` allocates a fresh `TGlyphRasterizer` (1,024 `TGlyphCell` entries, 64 `TGlyphSeg` entries, `FCoverage`) and copies `FCoverage` into `ABitmap.Data` on every cache miss. Reusing a rasterizer instance on `TFloriaFontEngine` and transferring `FCoverage` directly avoids repeated heap allocations and copies.
- **Quicksort worst case**: `SortCells` is recursive Quicksort with midpoint pivot and no insertion-sort cutoff or recursion guard.
- **Left-edge cell drop**: `AppendCell` (line 215) discards `AX < 0` instead of accumulating winding cover at `X = 0` (compare `canvas/src/main/pascal/floria.raster.cells.pas:155-161`). If floating-point rounding produces `ToSubpixel(X - XMin) = -1` when `X` equals `MinX`, dropping the cell can leave an unmatched winding cover across the scanline.

### 9. Untrusted font bounds and locale-sensitive CFF real parsing

- **Locations**: `text/src/main/pascal/floria.font.sfnt.pas`, `text/src/main/pascal/floria.font.cff.pas`
- `TFloriaFontFace.ParseTables` (`floria.font.sfnt.pas:268-271`) does not verify `Offset + Length <= Length(FData)` or guard against `UInt32` to `Int32` wraparound.
- `TFloriaFontFace.ParseCmap` (`floria.font.sfnt.pas:338-339, 386`) can overflow `Int32` on `SubAbs + 4` for crafted `SubRel` values and does not clamp `FGroupCount` against `CmapLen`.
- `TFloriaFontFace.ParseKern` (`floria.font.sfnt.pas:423-425`) does not clamp `FKernPairCount` against `SubLen` or table length.
- `TFloriaFontFace.ParseSimpleGlyph` (`floria.font.sfnt.pas:668-685`) does not check `P < AEndPos` in the flag/coordinate loops, allowing malformed glyphs to read into subsequent glyph records.
- `TCFFFont.ParseReal` (`floria.font.cff.pas:258`) uses `TryStrToFloat(S, V)`, which is sensitive to the process locale's decimal separator if it differs from `.`.

### 10. Incomplete state reset in `TFloriaFontFace.Unload` and missing `FLoaded` guard

- **Location**: `text/src/main/pascal/floria.font.sfnt.pas:180-190, 528-540`
- `Unload()` resets `FData`, `FTables`, `FCFF`, and boolean flags, but leaves `FCmapFormat`, `FCmapSubOffset`, `FNumGlyphs`, `FHmtxOffset`, `FLocaOffset`, `FGlyfOffset`, `FCblcOffset`, `FCbdtOffset`, `FKernPairsOff`, and `FKernPairCount` unchanged.
- `GetGlyphIndex` (line 528) does not check `FLoaded`. Calling `GetGlyphIndex` after `Unload()` or a failed reload still dispatches on the stale `FCmapFormat`.

### 11. Behavioral trade-offs to note (not regressions vs. prior FreeType wrapper)

- **Hinting disabled**: `TFloriaFontEngine` accepts and stores `FHinting` (`floria.font.engine.pas:162, 174-175`) but performs unhinted analytic rasterization. At small UI sizes (10-13 px) on 1x DPI displays, stems will appear softer than FreeType auto-hinted output.
- **`GPOS` kerning not parsed**: `TFloriaFontFace.ParseKern` only parses legacy `kern` v0 format 0 tables. Modern fonts without a `kern` table (such as `Ubuntu[wdth,wght].ttf` and `NotoSansCJK-Regular.ttc`) return zero kerning from `AddKerning` (this matches prior `FT_Get_Kerning` behavior; HarfBuzz shaping is required for `GPOS` kerning).

---

## Low-Severity Issues

### 12. Unused variables, fields, and imports

- `text/src/main/pascal/floria.font.sfnt.pas:557, 562`: `Key: UInt32` is computed in `GetKerningDesign` and never read.
- `text/src/main/pascal/floria.font.cff.pas:265, 400, 402, 831`: local variables `N` (`ParseDict`), `NextP` and `PrivOps` (`Load`), and `K` (`vvcurveto`) are unused.
- `text/src/main/pascal/floria.text.emoji.pas:37-38`: private fields `FStrikeWidth` and `FStrikeHeight` are initialized to 0 and never used.

### 13. Parameter naming convention inconsistencies

- `text/src/main/pascal/floria.font.outline.pas:36-38, 78`: parameters `Cx`, `Cy`, `C1x`, `C1y`, `C2x`, `C2y`, `Index` omit the `A` prefix used across the codebase.
- `text/src/main/pascal/floria.font.raster.pas:58-61, 74, 84, 133-159`: parameters `X0..Y3`, `TolSq`, `Depth`, `V`, `Shift` omit the `A` prefix.
- `text/src/main/pascal/floria.font.engine.pas:51, 53, 64`: parameters `G`, `WithOutline`, `NeedOutline` omit the `A` prefix.

### 14. Test coverage gaps

- **Location**: `text/src/test/pascal/floria.font.engine.test.pas`, `image/src/test/pascal/floria.image.test.pas`
- All tests in `Floria.Font.Engine.Test` silently `Exit` when system font paths are absent; there are no synthetic in-memory SFNT/CFF/rasterizer fixtures.
- `TestCFFCJKFont` only exercises `U+65E5`, which does not invoke `callsubr` (op 10) or `rlinecurve` (op 25), allowing the `FDSelect` Format 3 and `rlinecurve` defects to pass undetected.
- `TestKerningTable` asserts `GetKerningDesign(GidA, GidV) <= 0`, which passes even when kerning lookup returns `0`. For `DejaVuSans.ttf`, `('A', 'V')` has strictly negative kerning (`< 0`).
- `Floria.Image.Test` has no unit tests for the new 1/2/4/16-bit PNG scanline decoding or `tRNS` transparency handling added in `floria.image.png.pas`.

---

## Summary

The unit split (`Floria.Font.Outline`, `Floria.Font.SFNT`, `Floria.Font.CFF`, `Floria.Font.Raster`, `Floria.Font.Engine`, and the zero-FFI `Floria.Font.FreeType` facade) fits the `floria-text` module boundaries and compiles cleanly across the full reactor. High-severity items 1 through 5 should be resolved with targeted regression tests before committing this implementation.
