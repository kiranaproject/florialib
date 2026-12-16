# Generated XCB Bindings

The XCB binding units in `bindings/src/main/pascal/` are generated from C headers
with **blaise-bindgen** using Blaise flat unit naming. Their headers contain a `DO NOT EDIT` marker.

This directory records the mapping and regeneration commands so the generated
code is reproducible. The checked-in units do **not** currently record the exact
generator version; record it here before the next regeneration.

---

## Unit mapping

| Unit | Headers / library | Notes |
|---|---|---|
| `xcb` | `xcb` | Core protocol |
| `xcb_icccm` | `xcb-icccm` | ICCCM helpers |
| `xcb_ewmh` | `xcb-ewmh` | EWMH helpers |
| `xcb_randr` | `xcb-randr` | Contains a manual union workaround |
| `xcb_render` | `xcb-render` | |
| `xcb_shm` | `xcb-shm` | |
| `xcb_shape` | `xcb-shape` | |
| `xcb_xfixes` | `xcb-xfixes` | |
| `xcb_cursor` | `xcb-cursor` | |
| `xcb_keysyms` | `xcb-keysyms` | |
| `x11_keysymdef` | X11 `keysymdef.h` | Constant catalog |
| `xcb_composite` | `xcb-composite` | Currently hand-written |
| `xcb_damage` | `xcb-damage` | Currently hand-written |

`Floria.XCB.WM`, `Floria.XCB.WM.Compositor`, and the inline Xinerama bindings
in `floria.xcb.wm.pas` are hand-written first-party code, not generated.

---

## Regeneration commands

The generated headers use the following pattern:

```bash
bindgen --header /usr/include/xcb/xcb.h \
        --unit xcb \
        --lib xcb \
        --out bindings/src/main/pascal/xcb.pas

bindgen --header /usr/include/xcb/xcb_icccm.h \
        --unit xcb_icccm \
        --lib xcb-icccm \
        --out bindings/src/main/pascal/xcb_icccm.pas
```

Repeat for each row in the table. Record the exact bindgen version used:

```text
blaise-bindgen version: <record here>
```

Suggested pinned workflow:

1. Install the pinned blaise-bindgen release.
2. Run the commands above against a known header set (record the distribution
   and package versions).
3. Regenerate all units in one pass.
4. Run `DISPLAY=:0 LD_LIBRARY_PATH="/home/afumi/.local/usr/lib/x86_64-linux-gnu${LD_LIBRARY_PATH:+:${LD_LIBRARY_PATH}}" pasbuild test -m floria-bindings --compiler ~/.local/bin/blaise`.
5. Review the diff; generated code should change only where the headers or the
   generator changed.

---

## Known limitations

- `xcb_randr.pas` contains a hand-written variant record for
  `xcb_randr_notify_data_t` because the generator did not emit the C union.
  Regenerate once bindgen can represent unions; do not hand-edit other generated
  code.
- `xcb_composite` and `xcb_damage` are presently hand-written.
  They should move into the generated set when the generator supports their
  request/reply signatures.
- Xinerama is used only as a legacy multi-head fallback and is declared inline
  in `floria.xcb.wm.pas`. It should become a generated `xcb_xinerama`
  unit if it becomes a first-class dependency.

---

## Artifact policy

Generated `.ppu`/`.o` files belong in `target/`, never in `src/`. Do not commit
Lazarus `.compiled` caches or unit output directories.
