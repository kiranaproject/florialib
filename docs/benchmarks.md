# Benchmarking Guide (`tools/bench`)

`tools/bench` provides a unified PasBuild microbenchmark runner covering CSS cascading, widget layout containers, FTML tree loading/sync, CPU canvas drawing, display-list tile caching, text layout, GPU atlas/batching, and polygon boolean path operations.

---

## 1. Running Benchmarks

From the repository root:

```bash
# Run all suites with default settings (5 timed passes per benchmark)
./build.sh bench

# Run a single suite and save a baseline JSON snapshot
./build.sh bench --suite css --save /tmp/florialib_bench_baseline.json

# Compare current performance against a saved baseline
./build.sh bench --suite all --baseline /tmp/florialib_bench_baseline.json
```

CLI options accepted by [`tools/bench/src/main/pascal/floria_bench.pas`](../tools/bench/src/main/pascal/floria_bench.pas):

| Flag | Default | Description |
|---|---|---|
| `--suite <name>` | `all` | One of `all`, `css`, `layout`, `ftml`, `canvas`, `text`, `gpu`, `path` |
| `--passes <N>` | `5` | Number of timed iterations per benchmark (after warm-up) |
| `--save <path>` | unset | Write JSON sample data (`benchmarks` array) to `<path>` |
| `--baseline <path>` | unset | Compare `mean_ms` against a baseline JSON snapshot |
| `-h`, `--help` | — | Print CLI usage summary |

---

## 2. Benchmark Suites

| Suite | Benchmark Name | Operations Counted | Subsystem Exercised |
|---|---|---|---|
| `css` | `CSSResolve_500` | 500 resolves | `TCSSStyleResolver.ResolveStyle` in `Floria.CSS.Cascade` |
| `css` | `StyleSheet_1000` | 1,000 resolves | `TFtStyleSheet.ResolveStyle` in `Floria.Toolkit.CSS` |
| `layout` | `FlexGridBuildAndResize_10x` | 10 resize cycles | `TFtVBox`, `TFtHBox`, `TFtGrid`, and `TFtFormGrid` layout updates |
| `ftml` | `FTMLLoadAndSync_500` | 500 sync iterations | `TFtFTMLHost` FTML load, `BuildWidgetTree`, and `SyncProperties` |
| `canvas` | `CanvasCPU_20Frames` | 20 frames | `TFloriaCanvasCPU` clears, rects, rounded rects, outlines, shadows, and text |
| `canvas` | `TileCache_20Pans` | 20 pans | `TFloriaPicture`, `TFloriaTileCache.RenderViewport`, and tile eviction |
| `text` | `FontLayout1100_Para30` | 1,130 ops | `TFloriaFont.GetTextLayout` (1,100) and `TFloriaParagraph` layout (30) |
| `gpu` | `GPUAtlas300_Batch1000` | 1,300 ops | `TFloriaGPUAtlas` allocation/lookup (300) and `TFloriaRenderBatch` quads (1,000) |
| `path` | `PathOps_800v` | 4 boolean ops | `FloriaBooleanOp` union/difference/intersect/xor on 800-vertex geometry |

---

## 3. Determinism & Regression Workflow

1. **Checksum verification**: Every suite contributes numerical outputs into `GChecksum` and prints `checksum: <value>` at completion (full `--suite all` outputs `checksum: 4174090.57`). Any optimization change must keep the checksum unchanged.
2. **Baseline comparison**: Before editing a subsystem, install current modules (`./build.sh install`) and capture a baseline (`./build.sh bench --suite all --save /tmp/florialib_bench_baseline.json`).
3. **Iteration cycle**: Rebuild modified modules (`pasbuild install -m <module> --compiler ~/.local/bin/blaise`), verify unit tests (`DISPLAY=:0 pasbuild test -m <module>`), and re-run `./build.sh bench --suite <name> --baseline /tmp/florialib_bench_baseline.json`.
4. **Scaling study**: For multi-size quadratic/linear scaling checks on polygon booleans and offsets, inspect [tools/pathbench/README.md](../tools/pathbench/README.md).
