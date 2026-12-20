#!/usr/bin/env python3
"""Repository consistency checks for florialib.

Checks:
  * every library unit parses a valid Pascal unit header cleanly;
  * documentation links resolve and do not use machine-specific file:/// URLs;
  * no build artifacts are tracked in git;
  * zero agg_* or fpgui-framework references remain;
  * zero libfreetype C binding references remain;
  * zero xcb_* / libxcb C binding imports or references remain.
"""

from __future__ import annotations

import re
import subprocess
import sys
import xml.etree.ElementTree as ET
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent


def module_dirs() -> list[Path]:
    project_xml = ROOT / "project.xml"
    tree = ET.parse(project_xml)
    mods = [n.text.strip() for n in tree.findall("./modules/module") if n.text and n.text.strip()]
    if not mods:
        return [ROOT]
    return [ROOT / m for m in mods]


errors: list[str] = []


def fail(message: str) -> None:
    errors.append(message)


def source_units() -> dict[str, Path]:
    units: dict[str, Path] = {}
    for mod in module_dirs():
        src_main = mod / "src" / "main" / "pascal"
        if not src_main.exists():
            continue
        for path in sorted(src_main.rglob("*.pas")):
            text = path.read_text(encoding="utf-8", errors="replace")
            match = re.search(r"(?im)^\s*unit\s+([A-Za-z0-9_.]+)\s*;", text)
            if match:
                unit_name = match.group(1)
                if unit_name in units:
                    fail(f"duplicate unit name {unit_name}: {path.relative_to(ROOT)}")
                units[unit_name] = path
            else:
                fail(f"cannot determine unit name: {path.relative_to(ROOT)}")
    return units


LINK_RE = re.compile(r"\[[^\]]*\]\(([^)]+)\)")


def markdown_files() -> list[Path]:
    files = [ROOT / "README.md", ROOT / "roadmap.md", ROOT / "GEMINI.md"]
    files.extend(sorted((ROOT / "docs").glob("*.md")))
    files.extend(sorted((ROOT / ".agents").rglob("*.md")))
    return [path for path in files if path.exists()]


def check_docs() -> None:
    for path in markdown_files():
        text = path.read_text(encoding="utf-8", errors="replace")
        for target in LINK_RE.findall(text):
            target = target.strip()
            if target.startswith("file:///"):
                fail(f"{path.relative_to(ROOT)}: absolute file link is not portable: {target}")
                continue
            if target.startswith(("http://", "https://", "mailto:", "#")):
                continue
            target = target.split("#", 1)[0].strip("<>")
            if not target:
                continue
            resolved = (path.parent / target).resolve()
            if not resolved.exists():
                fail(
                    f"{path.relative_to(ROOT)}: broken link: {target} "
                    f"(resolved to {resolved.relative_to(ROOT) if resolved.is_relative_to(ROOT) else resolved})"
                )


def check_tracked_artifacts() -> None:
    try:
        tracked = subprocess.check_output(
            ["git", "ls-files"], cwd=ROOT, text=True, stderr=subprocess.PIPE
        ).splitlines()
    except (OSError, subprocess.CalledProcessError) as exc:
        fail(f"cannot run git ls-files: {exc}")
        return

    artifacts = (".o", ".ppu", ".compiled", ".bak", ".lps", ".a", ".so", ".dll")
    for name in tracked:
        if name.endswith(artifacts) or name.startswith("src/main/pascal/lib/"):
            fail(f"build artifact is tracked in git: {name}")


def check_dependency_docs() -> None:
    project_xml = (ROOT / "project.xml").read_text(encoding="utf-8", errors="replace")
    if "fpgui-framework" in project_xml.lower():
        fail("project.xml still declares fpgui-framework dependency")

    agg_re = re.compile(r"\bagg_[a-z0-9_]+\b", re.IGNORECASE)
    freetype_re = re.compile(r"\blibfreetype\b|FT_Init_FreeType|FT_New_Face|FT_Load_Glyph", re.IGNORECASE)
    xcb_code_re = re.compile(r"\bxcb_[a-z0-9_]+\b|\blibxcb(?:-[a-z0-9_]+)?\b|\bx11_keysymdef\b|\bFloria\.XCB(?:\.[A-Za-z0-9_]+)?\b", re.IGNORECASE)
    xcb_uses_re = re.compile(r"(?i)^\s*(?:uses|,)?\s*xcb(?:_[a-z0-9_]+)?\b")
    scan_dirs: list[Path] = [ROOT / "tools"]
    for mod in module_dirs():
        scan_dirs.append(mod / "src" / "main" / "pascal")
        scan_dirs.append(mod / "src" / "test" / "pascal")
    for scan_dir in scan_dirs:
        if not scan_dir.exists():
            continue
        for path in sorted(scan_dir.rglob("*.pas")):
            text = path.read_text(encoding="utf-8", errors="replace")
            if agg_re.search(text):
                fail(f"{path.relative_to(ROOT)}: still references agg_* unit")
            if freetype_re.search(text):
                fail(f"{path.relative_to(ROOT)}: still references libfreetype C bindings")
            for idx, line in enumerate(text.splitlines(), start=1):
                code = line.split("//", 1)[0].strip()
                if not code:
                    continue
                if xcb_code_re.search(code) or xcb_uses_re.search(code):
                    fail(f"{path.relative_to(ROOT)}:{idx}: still references XCB binding/library")
                    break

    gemini = (ROOT / "GEMINI.md").read_text(encoding="utf-8", errors="replace")
    if "is not used" not in gemini.lower():
        fail("GEMINI.md must document that fpgui-framework is not used")


def main() -> int:
    units = source_units()
    check_docs()
    check_tracked_artifacts()
    check_dependency_docs()

    if errors:
        print("Repository checks failed:", file=sys.stderr)
        for error in errors:
            print(f"  - {error}", file=sys.stderr)
        return 1

    print(f"Repository checks passed ({len(units)} library units).")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
