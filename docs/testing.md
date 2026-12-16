# Testing

`florialib` uses FPCUnit across module `src/test/pascal/TestRunner.pas` suites covering CSS, XML, HTML, SVG, image codecs, canvas/graphics, path operations, text layout, display lists, GPU batching, XCB bindings, the window manager, toolkit widgets, and declarative FTML hosting.

---

## 1. Running the suite

```bash
export LD_LIBRARY_PATH="/home/afumi/.local/usr/lib/x86_64-linux-gnu${LD_LIBRARY_PATH:+:${LD_LIBRARY_PATH}}"
DISPLAY=:0 ./build.sh test
```

`./build.sh` regenerates the toolkit icon/theme Pascal resource units (`scripts/generate-toolkit-resources.py`), exports `LIBRARY_PATH` for XCB link resolution, and invokes `pasbuild test --compiler "${BLAISE_BIN}"`. Note that `LD_LIBRARY_PATH` must include the directory containing unversioned `libxcb-*.so` symlinks when executing compiled `./TestRunner` binaries.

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

Some XCB and GPU tests are only meaningful with a real display or OpenGL
implementation. They can silently skip otherwise, which makes a green run
misleading. Set these environment variables to turn a missing dependency into a
test failure:

| Variable | Effect |
|---|---|
| `FLORIA_REQUIRE_DISPLAY=1` | Fails if `xcb_connect` cannot reach an X display |
| `FLORIA_REQUIRE_GL=1` | Fails if the OpenGL/GLES loader cannot find a usable library |

Example headless run:

```bash
Xvfb :99 -screen 0 1280x1024x24 &
export DISPLAY=:99
export FLORIA_REQUIRE_DISPLAY=1
export FLORIA_REQUIRE_GL=1
export LIBGL_ALWAYS_SOFTWARE=1
export LD_LIBRARY_PATH="/home/afumi/.local/usr/lib/x86_64-linux-gnu${LD_LIBRARY_PATH:+:${LD_LIBRARY_PATH}}"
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
