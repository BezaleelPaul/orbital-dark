#!/usr/bin/env python3
"""
ORBITAL DARK — Plymouth theme validator.

Plymouth's script dialect has no error recovery: a single bad token aborts the
boot splash and drops you to a text splash. This checker does four things, in
increasing order of authority:

  1. Lexical sanity — balanced braces/parens, unterminated strings/comments.
  2. Referenced-asset check — every Image("x.png") must exist on disk.
  3. API whitelist — every Plymouth.*/Image.*/Sprite.*/Math.* member must be one
     we verified against script.so and libply-splash-graphics.
  4. Real parse — calls the shipped libply script parser (script_parse_file)
     through ctypes. This is the definitive answer: it is the same parser that
     runs during boot.

Exit status is 0 only when every stage passes.
"""

from __future__ import annotations

import ctypes
import re
import sys
from pathlib import Path

THEME_DIR = Path(__file__).resolve().parent.parent / "plymouth" / "theme" / "org.orbital.dark"
SCRIPT = THEME_DIR / "org.orbital.dark.script"
CONFIG = THEME_DIR / "org.orbital.dark.plymouth"

# Members confirmed present in script.so (strings + disassembly) and
# libply-splash-graphics / libply-splash-core.
ALLOWED = {
    "Plymouth": {
        "GetMode",
        "SetRefreshRate",
        "SetRefreshFunction",
        "SetBootProgressFunction",
        "SetDisplayNormalFunction",
        "SetDisplayPasswordFunction",
        "SetDisplayMessageFunction",
        "SetUpdateStatusFunction",
        "SetQuitFunction",
        "SetKeyboardFunction",
        "Quit",
    },
    "Image": {"Text", "Scale", "Rotate", "Crop", "Tile"},
    "Sprite": {"SetImage", "SetPosition", "SetOpacity", "SetZ"},
    "Math": {
        "Abs", "ATan2", "Clamp", "Cos", "Int", "Max", "Min",
        "Pi", "Sin", "Sqrt", "Tan",
    },
    "String": {"Length", "CharAt"},
}

CONFIG_KEYS = {"Name", "Description", "ModuleName", "ImageDir", "ScriptFile"}


def strip_code(text: str) -> str:
    """Blank out comments and string literals, preserving offsets/newlines."""
    out = []
    i, n = 0, len(text)
    while i < n:
        ch = text[i]
        if ch == "#" or (ch == "/" and i + 1 < n and text[i + 1] == "/"):
            j = text.find("\n", i)
            j = n if j < 0 else j
            out.append(" " * (j - i))
            i = j
        elif ch == "/" and i + 1 < n and text[i + 1] == "*":
            j = text.find("*/", i + 2)
            j = n if j < 0 else j + 2
            chunk = text[i:j]
            out.append("".join(c if c == "\n" else " " for c in chunk))
            i = j
        elif ch == '"':
            j = i + 1
            while j < n and text[j] != '"':
                j += 2 if text[j] == "\\" else 1
            j = min(j + 1, n)
            out.append('"' + " " * max(0, j - i - 2) + ('"' if j - 1 > i else ""))
            i = j
        else:
            out.append(ch)
            i += 1
    return "".join(out)


def line_of(text: str, pos: int) -> int:
    return text.count("\n", 0, pos) + 1


def check_balance(text: str) -> list[str]:
    errors = []
    pairs = {"}": "{", ")": "("}
    stack: list[tuple[str, int]] = []
    for i, ch in enumerate(text):
        if ch in "{(":
            stack.append((ch, i))
        elif ch in "})":
            if not stack:
                errors.append(f"line {line_of(text, i)}: stray '{ch}'")
            elif stack[-1][0] != pairs[ch]:
                op, oi = stack.pop()
                errors.append(
                    f"line {line_of(text, i)}: '{ch}' closes '{op}' opened on line {line_of(text, oi)}"
                )
            else:
                stack.pop()
    for op, oi in stack:
        errors.append(f"line {line_of(text, oi)}: unclosed '{op}'")
    return errors


def check_assets(text: str) -> list[str]:
    errors = []
    for m in re.finditer(r'Image\(\s*"([^"]+)"\s*\)', text):
        name = m.group(1)
        if not (THEME_DIR / name).is_file():
            errors.append(f"line {line_of(text, m.start())}: missing asset {name!r}")
    return errors


def check_api(text: str) -> list[str]:
    errors = []
    for m in re.finditer(r"\b(Plymouth|Image|Sprite|Math|String)\.([A-Za-z_]\w*)", text):
        ns, member = m.group(1), m.group(2)
        if member not in ALLOWED[ns]:
            errors.append(f"line {line_of(text, m.start())}: unknown {ns}.{member}()")
    # Function-style namespace calls must be Parenthesised; `Image.Text` is fine,
    # `Plymouth.SetQuitFunction` is a normal call. Nothing further to assert.
    return errors


def check_config() -> list[str]:
    errors = []
    seen = {}
    for raw in CONFIG.read_text().splitlines():
        line = raw.strip()
        if not line or line.startswith("#") or "=" not in line:
            continue
        key, _, value = line.partition("=")
        key = key.strip()
        if key not in CONFIG_KEYS:
            errors.append(f"{CONFIG.name}: unknown key {key!r}")
        seen[key] = value.strip()
    for required in ("Name", "ModuleName", "ImageDir", "ScriptFile"):
        if required not in seen:
            errors.append(f"{CONFIG.name}: missing required key {required!r}")
    if seen.get("ModuleName") != "script":
        errors.append(f"{CONFIG.name}: ModuleName is {seen.get('ModuleName')!r}, expected 'script'")
    if seen.get("ImageDir") != "/usr/share/plymouth/themes/org.orbital.dark":
        errors.append(f"{CONFIG.name}: ImageDir must be the installed absolute path")
    script_file = seen.get("ScriptFile", "")
    # ScriptFile is written for the installed location, so validate by basename
    # beside the config (the project copy) rather than by absolute path.
    if script_file and not (THEME_DIR / Path(script_file).name).is_file():
        errors.append(f"{CONFIG.name}: ScriptFile {script_file!r} not found beside config")
    return errors


SCRIPT_PLUGIN = Path("/usr/lib/x86_64-linux-gnu/plymouth/script.so")


def check_parse() -> list[str]:
    """Run the real parser. Returns [] on success.

    script_parse_file lives in the *plugin* (plymouth/script.so), not in
    libply-splash-core. The core lib is loaded globally first because the
    plugin resolves ply_* symbols against it at load time.
    """
    for core in ("libply-splash-core.so.5", "libply-splash-core.so"):
        try:
            ctypes.CDLL(core, mode=ctypes.RTLD_GLOBAL)
            break
        except OSError:
            continue

    lib = None
    for cand in (str(SCRIPT_PLUGIN), "script.so"):
        try:
            lib = ctypes.CDLL(cand, mode=ctypes.RTLD_GLOBAL)
            break
        except OSError:
            continue
    if lib is None:
        return [f"could not load the Plymouth script plugin ({SCRIPT_PLUGIN})"]

    parse = lib.script_parse_file
    parse.restype = ctypes.c_void_p
    parse.argtypes = [ctypes.c_char_p]
    # A non-NULL handle means the whole file parsed. We deliberately leak it:
    # this is a one-shot check in a short-lived process.
    handle = parse(str(SCRIPT).encode())
    if not handle:
        return ["script_parse_file() rejected the file (see parser output above)"]
    return []


def main() -> int:
    if not SCRIPT.is_file():
        print(f"FAIL  script not found: {SCRIPT}")
        return 2

    text = SCRIPT.read_text()
    code = strip_code(text)

    stages = [
        ("structure", check_balance(code)),
        ("assets", check_assets(text)),
        ("api", check_api(code)),
        ("config", check_config()),
        ("parser", check_parse()),
    ]

    failed = 0
    for name, errors in stages:
        if errors:
            failed += 1
            print(f"FAIL  {name}")
            for err in errors:
                print(f"        {err}")
        else:
            print(f"ok    {name}")

    if failed:
        print(f"\n{failed} stage(s) failed")
        return 1
    print(f"\nall checks passed — {SCRIPT.name} ({len(text)} bytes)")
    return 0


if __name__ == "__main__":
    sys.exit(main())
