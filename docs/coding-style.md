# Coding Standards & Contributor Guide

All units and test suites in `florialib` target the **Blaise Compiler (`0.16.0+`)** and follow shared Object Pascal conventions across the Floria project family.

---

## 1. Compiler Dialect & Unit Headers

Every library unit begins with a flat dot-separated unit header and role banner:

```pascal
unit Floria.<Subsystem>.<Role>;

interface
```

- **Target Compiler**: Blaise Compiler `0.16.0+`. Free Pascal `{$mode objfpc}{$H+}` and `{$modeswitch advancedrecords}` directives are not used.
- **Static Methods**: Declare static methods on `record` and `class` types with `static` directly, rather than `class function` or `class procedure`.
- **Standard Numeric & String Types**: Prefer sized/canonical types (`Int32`, `Int64`, `UInt32`, `Float64`, `Byte`, `string`) over legacy `Integer`, `Double`, and `AnsiString`.
- **Strings**: Strings are 0-based byte sequences (`S[0]` is the first byte; `Pos(Sub, S)` returns `-1` when absent).

Generated bindings (`bindings/src/main/pascal/xcb*.pas`, `x11_keysymdef.pas`) are leaves generated from C headers; keep their regeneration headers intact and do not reformat them.

---

## 2. Mandatory Empty Parentheses `()` on Zero-Parameter Routines

To distinguish callable routines from fields and properties:

### 2.1 Routine Declarations

Every zero-parameter `procedure`, `function`, `constructor`, or `destructor` declaration **must** include empty parentheses `()`:

```pascal
// Correct
procedure Invalidate(); virtual;
function GetChildCount(): Int32;
constructor Create();
destructor Destroy(); override;

// Incorrect: omitting parentheses
procedure Invalidate;
function GetChildCount: Int32;
constructor Create;
destructor Destroy; override;
```

### 2.2 Routine Call Sites

Every call to a zero-parameter routine **must** include empty parentheses `()`:

```pascal
// Correct
List := TObjectList.Create();
try
  Invalidate();
  inherited Destroy();
finally
  List := nil;
end;

// Incorrect: omitting parentheses
List := TObjectList.Create;
Invalidate;
inherited Destroy;
```

Properties and record fields do not use parentheses (for example `Btn.Visible := True;`).

---

## 3. Comment Conventions

- Use `//` line comments for inline documentation, code comments, and section dividers.
- Avoid `{ ... }` comments containing `{`, `}`, `[`, or `]` characters; use `(* ... *)` if a multi-line comment embeds brace characters.

```pascal
// Correct:
// Section divider comment
// Simple block with contents: curly-brace or paren block.

(* Multi-line comment explaining { and } block tokens. *)
```

---

## 4. Identifier Casing & Naming Conventions

| Element | Format | Prefix / Rule | Example |
|---|---|---|---|
| **Unit Filenames** | Lowercase | Dot-separated lowercase `.pas` | `floria.css.values.pas`, `floria.font.pas` |
| **Unit Declarations** | PascalCase | Declared inside file header | `unit Floria.CSS.Values;` |
| **Classes / Records** | PascalCase | `T` prefix | `TCSSColor`, `TCSSStyleBlock` |
| **Interfaces** | PascalCase | `I` prefix | `ICSSElement`, `ICSSTokenListener` |
| **Private Fields** | PascalCase | `F` prefix | `FTagName`, `FParent` |
| **Arguments / Params** | PascalCase | `A` prefix | `const AName: string` |
| **Constants** | `ALL_CAPS` | Underscore separated | `MAX_ELEMENTS`, `DEFAULT_DPI` |
| **Enum Types** | PascalCase | `T` prefix | `TCSSDisplay`, `TCSSUnit` |
| **Enum Values** | Mixed | 2–3 letter lowercase prefix | `cdBlock`, `cdFlex`, `cuPx`, `cuAuto` |
| **Properties** | PascalCase | Maps to `F` field | `property Width: Float64 read FWidth;` |
| **Local Variables** | PascalCase | Descriptive names | `CurrentNode`, `ParsedColor` |

---

## 5. Memory Ownership & Blaise ARC

Under Blaise Automatic Reference Counting (ARC):

- **No `.Free()` calls**: Objects are deallocated automatically when their last strong reference leaves scope or is set to `nil` (`Obj := nil;`).
- **Break Retain Cycles**: Store parent back-references (such as `Parent` fields on widgets, DOM nodes, or bindings) with `[Weak]`, or explicitly clear child lists during `Destroy()`.
- **Collections**: `TObjectList` (`Contnrs`) with `OwnsObjects = True` and generic `TList<T>` / `TDictionary<K, V>` manage element lifetimes cleanly. Never store one object instance in two independent owning lists.
- **Dynamic Arrays**: Clear dynamic arrays stored in long-lived instances inside `Destroy()` with `SetLength(FArr, 0)`.

```pascal
List := TStringList.Create();
try
  PopulateList(List);
  ProcessList(List);
finally
  List := nil;
end;
```

---

## 6. Compile-Time Resources

- Prefer generated Pascal resource units (`scripts/generate-toolkit-resources.py`, `tools/ftml-embed --out <unit.pas>`) or Blaise `{$EMBED 'path'}` / `{$EMBEDSTR 'path'}` directives instead of FPC binary `.res` archives.

---

## 7. Testing & PasBuild Workflow

### Dependencies

Core `florialib` modules (`bindings/` through `toolkit/`) have zero external Pascal package dependencies. Optional `ftml/` (`floria-ftml`) depends on `floriajs` installed in `~/.pasbuild/repository/`.

### Commands

```bash
# Repository checks (unit headers, doc links, clean dependency policy)
python3 scripts/check-repo.py

# Install all 12 modules and ftml_embed to ~/.pasbuild/repository/
./build.sh install

# Run all 12 module test suites
DISPLAY=:0 LD_LIBRARY_PATH="/home/afumi/.local/usr/lib/x86_64-linux-gnu${LD_LIBRARY_PATH:+:${LD_LIBRARY_PATH}}" ./build.sh test

# Run tests on a single module during iteration
DISPLAY=:0 pasbuild test -m floria-toolkit --compiler ~/.local/bin/blaise

# Run subsystem microbenchmarks
./build.sh bench --suite all
```

### Adding a New Unit

1. Create `<module>/src/main/pascal/<module>.<role>.pas` (for example `core/src/main/pascal/floria.example.pas`).
2. Follow Blaise conventions (`static`, `Int32`/`Float64`/`string`, 0-based byte strings, mandatory `()`, ARC `:= nil`).
3. Create the matching test unit in `<module>/src/test/pascal/<module>.<role>.test.pas`.
4. Register the test class in its `initialization` section:
   ```pascal
   initialization
     RegisterTest(TMyTestSuite);
   end.
   ```
5. Add the unit to `<module>/src/test/pascal/TestRunner.pas`.
6. Run `./build.sh install`, `DISPLAY=:0 ./build.sh test`, and `python3 scripts/check-repo.py`.
