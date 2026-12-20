# Testing

`florialib` uses FPCUnit across module `src/test/pascal/TestRunner.pas` suites covering CSS, XML, HTML, SVG, image codecs, canvas/graphics, path operations, text layout, display lists, GPU batching, pure-Pascal X11 protocol/WM extensions, toolkit widgets, and declarative FTML hosting.

---

## 1. Running the suite

```bash
DISPLAY=:0 ./build.sh test
```

`./build.sh` regenerates the toolkit icon/theme Pascal resource units (`scripts/generate-toolkit-resources.py`) and invokes `pasbuild test --compiler "${BLAISE_BIN}"`. Because all X11 protocol and WM code uses `Floria.X11.*` directly over Unix/TCP sockets, no `libxcb-*.so` symlinks or `LD_LIBRARY_PATH` overrides are needed.

To run tests for a single module without running downstream `floria-ftml` tests:

```bash
DISPLAY=:0 pasbuild test -m floria-canvas --compiler ~/.local/bin/blaise
```

A clean build and full reactor test run:

```bash
./build.sh clean && DISPLAY=:0 ./build.sh test
```

The runner supports the standard FPCUnit flags; module `project.xml` descriptors pass `--all --format=plain`.

For performance regression checks, see [Benchmarking Guide](benchmarks.md) (`./build.sh bench`).

---

## 2. Test data and scratch files

Tests must not write into the repository source tree or depend on a writable
`/tmp`. The SVGZ file test uses `target/test-tmp`, created next to the test
runner inside `svg/`. If that location is not writable, it falls back to the
system temp directory.

If you add a test that needs a fixture, put it under `<module>/src/test/resources/`
(or a dedicated subdirectory) and resolve it relative to the repository root or
the test runner, not by an absolute workstation path.

The optional baseline-JPEG decoding test reads a real image only when
`FLORIA_TEST_JPEG` points to an existing JPEG file:

```bash
FLORIA_TEST_JPEG=/path/to/photo.jpg pasbuild test -m floria-image --compiler ~/.local/bin/blaise
```

Without it, the test skips rather than depending on a developer-specific path.

---

## 3. Headless and GPU requirements

Some X11 and GPU tests require a live X server or OpenGL/EGL implementation and skip otherwise. Set these environment variables to turn a missing display, GPU, or DRI3 capability into a test failure:

| Variable | Effect |
|---|---|
| `FLORIA_REQUIRE_DISPLAY=1` | Fails if `TX11Connection.Connect` cannot reach an X display |
| `FLORIA_REQUIRE_GL=1` | Fails if the OpenGL/GLES loader cannot find a usable library |
| `FLORIA_REQUIRE_DRI3=1` | Fails if `TFtEGLWindow` does not activate its DRI3/GBM swapchain |

Example headless run:

```bash
Xvfb :99 -screen 0 1280x1024x24 &
export DISPLAY=:99
export FLORIA_REQUIRE_DISPLAY=1
export FLORIA_REQUIRE_GL=1
export LIBGL_ALWAYS_SOFTWARE=1
./build.sh test
```

Mesa's `llvmpipe` provides a software GL implementation suitable for CI.

---

## 4. CI script

`scripts/ci.sh` performs:

1. `scripts/check-repo.py` (unit headers, doc links, tracked artifacts, and clean dependency policy).
2. A clean build and full test run (`./build.sh clean && ./build.sh test`, wrapped in `xvfb-run` when no display is set).
3. `./build.sh install`.

CI should set `FLORIA_REQUIRE_DISPLAY=1` and `FLORIA_REQUIRE_GL=1` after
provisioning Xvfb and Mesa. The script assumes Blaise and Pasbuild (plus `floriajs`
when building `floria-ftml`) are installed.

---

## 5. Windows cross-compilation and Wine / VM testing

From a Linux workstation with Blaise and `wine` installed, cross-compile and execute the `windows-x86_64` test suites using [`scripts/windows-test.sh`](../scripts/windows-test.sh):

```bash
# Cross-compile and run all cross-platform modules under Wine
./scripts/windows-test.sh wine

# Include the sibling floriajs test suite
./scripts/windows-test.sh wine core path image dom text canvas svg gpu win32 toolkit ftml floriajs

# Cross-compile only (outputs to target/windows/)
./scripts/windows-test.sh build

# Clear target/windows/ (recommended after changing class layouts)
./scripts/windows-test.sh clean

# Copy compiled test runners to a local QEMU/KVM Windows VM and run via SSH
WINDOWS_VM_HOST=winvm ./scripts/windows-test.sh vm
```

`scripts/ci.sh` also runs the Wine verification pass automatically when `FLORIA_RUN_WINE_TESTS=1` is exported and `wine` is on `PATH`. See [Windows Platform Roadmap](windows-roadmap.md) for the three-tier verification workflow.

---

## 5. Adding tests

1. Create `<module>/src/test/pascal/floria.<subsystem>.test.pas` (or add to an
   existing suite).
2. Publish test methods on a `TTestCase` subclass.
3. Call `RegisterTest(TMyTestSuite)` in the unit's `initialization` section.
4. Add the unit to `<module>/src/test/pascal/TestRunner.pas`'s `uses` clause.
5. Run `DISPLAY=:0 pasbuild test -m <module> --compiler ~/.local/bin/blaise` and
   confirm `E:0 F:0`.
6. Run `python3 scripts/check-repo.py` and `./build.sh install`.

Do not hardcode the total test count in documentation; use the test runner or a
CI badge instead.
