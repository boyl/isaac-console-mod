"""Static validation for the self-contained Chinese Workshop package."""

from __future__ import annotations

import hashlib
import sys
import xml.etree.ElementTree as ET
from pathlib import Path

from PIL import Image
from validate_hd_payload import validate_hd_payload


DISPLAY_VERSION = "2.5.37"
METADATA_VERSION = "2.5.37"
WORKSHOP_ID = "3776882944"
EXPECTED_PREVIEW_SHA256 = "E187031C27C032EB11DBD2943BC75A4067E2FEA250A155B8DB3B08F06CFDB7C9"

REQUIRED_FILES = {
    "main.lua",
    "metadata.xml",
        "content/shaders.xml",
    "preview.png",
    "FONT-LICENSE-OFL.txt",
    "THIRD-PARTY-DATA.md",
    "THIRD-PARTY-FONTS.md",
    "resources/font/fusion/10.fnt",
    "resources/font/fusion/10_0.png",
    "resources/font/fusion/12.fnt",
    "resources/font/fusion/12_0.png",
    "resources/font/fusion/12_1.png",
    "resources/font/fusion/LICENSE-OFL",
    "resources/font/isaac_console_fusion10.fnt",
    "resources/font/isaac_console_fusion10_0.png",
    "resources/font/isaac_console_fusion12.fnt",
    "resources/font/isaac_console_fusion12_0.png",
    "resources/font/isaac_console_fusion12_1.png",
    "resources/font/isaac_console_zh.fnt",
    "resources/font/isaac_console_zh_0.png",
    "resources/gfx/ui/isaac_console_pixel.anm2",
    "resources/gfx/ui/isaac_console_pixel.png",
    "scripts/data.lua",
    "scripts/item_icons.lua",
    "scripts/keyboard_input.lua",
    "scripts/controller_shortcut.lua",
    "scripts/collectible_pedestals.lua",
    "resources/gfx/ui/isaac_console_item.anm2",
    "resources/gfx/ui/isaac_console_cards.anm2",
    "scripts/command_specs.lua",
    "scripts/command_catalog.lua",
    "scripts/custom_commands.lua",
    "scripts/official_objects.lua",
    "scripts/object_pinyin_aliases.lua",
    "scripts/pinyin_aliases.lua",
    "scripts/search_aliases.lua",
}


def fail(message: str) -> None:
    raise AssertionError(message)


def main() -> int:
    if len(sys.argv) != 2:
        print("usage: validate_workshop_mod_zh.py <mod-dir>", file=sys.stderr)
        return 2

    root = Path(sys.argv[1]).resolve()
    package_files = {
        path.relative_to(root).as_posix()
        for path in root.rglob("*")
        if path.is_file()
    }
    required = REQUIRED_FILES | validate_hd_payload(root)
    missing = sorted(required - package_files)
    unexpected = sorted(package_files - required)
    if missing:
        fail(f"missing files: {missing}")
    if unexpected:
        fail(f"unrelated files found in Workshop package: {unexpected}")
    forbidden = {".exe", ".dll", ".hta", ".ps1", ".cmd", ".bat"}
    offenders = sorted(path.as_posix() for path in root.rglob("*") if path.suffix.lower() in forbidden)
    if offenders:
        fail(f"external executable/script found: {offenders}")

    metadata = ET.parse(root / "metadata.xml").getroot()
    expected_metadata = {
        "name": "Isaac Chinese Console",
        "directory": "isaac_chinese_console_workshop",
        "id": WORKSHOP_ID,
        "version": METADATA_VERSION,
        "visibility": "Public",
    }
    for field, expected in expected_metadata.items():
        if (metadata.findtext(field) or "").strip() != expected:
            fail(f"metadata {field} mismatch")

    main_lua = (root / "main.lua").read_text(encoding="utf-8")
    checks = {
        "Chinese Mod registration": 'RegisterMod("Isaac Chinese Console", 1)',
        "display version": f'local VERSION = "{DISPLAY_VERSION}"',
        "named controller Y details": 'controllerButton("BUTTON_Y")',
        "semantic details paging": "function Presentation.advanceDetails(entries)",
        "contextual device help": "function Presentation.entryHintCandidates(entry, isFavorite, effectPageCount)",
        "semantic Toast layout": "function Presentation.toastLines(toast, width)",
        "semantic Toast colors": "Presentation.toastColors[kind]",
        "measured layout": "local function computeLayout(screenWidth, screenHeight)",
        "native pause detection": "Game():IsPaused()",
        "Game Over semantic state": 'state.runEndState = isGameOver and "game_over" or "ending"',
        "Game Over callback": "ModCallbacks.MC_POST_GAME_END, onGameEnd",
        "Game Over regular-command gate": 'state.runEndState == "game_over" and not (spec and spec.phase == "render")',
        "Game Over late-render callback": "ModCallbacks.MC_GET_SHADER_PARAMS, Presentation.onLateOverlayShader",
        "Game Over late-render isolation": 'state.runEndState ~= "game_over" or not state.open',
        "favorite state": "function FavoriteModel.finalizeOrder(forceAvailableCatalog)",
        "optional MCM command-close setting": "普通命令执行后关闭界面: ",
        "shared setting definitions": "InputSettingsUI.specs = {",
        "shared transactional setting update": "function InputSettingsUI.applySetting(settingId, value)",
        "eight-card built-in settings": 'id = "close_after_command_toggle"',
        "generic setting capture": 'state.inputMode = "setting_capture"',
        "candidate release isolation": 'calibration.stage = "candidate_release"',
        "capture before global open": 'state.open and state.inputMode == "setting_capture"',
    }
    for label, needle in checks.items():
        if needle not in main_lua:
            fail(f"missing implementation: {label}")
    for forbidden_source in ('controllerButton("BUTTON_Y",', "IS_REPENTOGON"):
        if forbidden_source in main_lua:
            fail(f"runtime-specific controller behavior remains: {forbidden_source}")

    if "lateOverlayEnabled = true" not in main_lua:
        fail("death menu requires the Lua late-render path")
    shader = root / "content/shaders.xml"
    if hashlib.sha256(shader.read_bytes()).hexdigest() != "757152ff46b94c22c671bf2aff8eab3c1c13426e1e8e9ebb05a95a71a3be523e":
        fail("late-render shader differs from the verified death-depth resource")

    animation_root = ET.parse(root / "resources/gfx/ui/isaac_console_pixel.anm2").getroot()
    animation_info = animation_root.find("Info")
    if animation_info is None or animation_info.get("Version") != "31":
        fail("UI ANM2 must use the Repentance-compatible Version 31 structure")
    with Image.open(root / "resources/gfx/ui/isaac_console_pixel.png") as image:
        if image.size != (1, 1):
            fail("UI pixel texture must be 1x1")

    preview = root / "preview.png"
    preview_sha256 = hashlib.sha256(preview.read_bytes()).hexdigest().upper()
    if preview_sha256 != EXPECTED_PREVIEW_SHA256:
        fail("Workshop preview differs from the verified remote preview")
    if preview.stat().st_size > 1_000_000:
        fail("Workshop preview exceeds 1 MB")

    print("validation ok")
    print(f"identity: Isaac Chinese Console {DISPLAY_VERSION}; workshop_id={WORKSHOP_ID}")
    print(f"package: {len(package_files)} allowlisted files; preview={preview_sha256}")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
