#!/usr/bin/env python3
"""Run the copied foundation suites with the standalone Luau CLI."""

import argparse
import json
from pathlib import Path
import subprocess
import tempfile

ROOT = Path(__file__).resolve().parents[1]


def factory(name, source):
    return f"local {name} = function()\n{(ROOT / source).read_text()}\nend\n"


def run_generated(luau, sources, tests):
    text = "".join(factory(name, source) for name, source in sources.items())
    text += (ROOT / "tests" / tests).read_text()
    with tempfile.TemporaryDirectory(prefix="build-battle-tests-") as temporary:
        runner = Path(temporary) / "runner.luau"
        runner.write_text(text)
        subprocess.run([luau, str(runner)], cwd=ROOT, check=True)


def startup(luau, rojo):
    sources = [
        "src/server/Start.server.luau", "src/server/Loader/init.luau",
        "src/client/init.client.luau", "src/shared/Config.luau",
        "src/shared/Modules/ModuleLoader.luau", "src/shared/Modules/Loader/Loader.luau",
        "src/ui/Helpers/UiLoader.luau", "src/shared/Modules/Client/Ui.luau", "src/ui/init.luau",
    ]
    text = "local factories = {}\n"
    for source in sources:
        text += f"factories[{json.dumps(source)}] = function()\n{(ROOT / source).read_text()}\nend\n"
    text += (ROOT / "tests/project-startup.luau").read_text()
    with tempfile.TemporaryDirectory(prefix="build-battle-startup-") as temporary:
        sourcemap = Path(temporary) / "sourcemap.json"
        subprocess.run([rojo, "sourcemap", "default.project.json", "--include-non-scripts", "--output", str(sourcemap)], cwd=ROOT, check=True)
        text += "\nlocal function buildTree() local nodes = {}\n"
        next_id = 0

        def append_node(node, parent=0):
            nonlocal text, next_id
            next_id += 1
            current = next_id
            source = next((path.replace("\\", "/") for path in node.get("filePaths", []) if path.endswith(".luau")), "")
            values = ", ".join(json.dumps(value) for value in (node["name"], node["className"]))
            text += f"nodes[{current}] = node({values}, nodes[{parent}], {json.dumps(source)})\n"
            if node["name"] != "Packages":
                for child in node.get("children", []):
                    append_node(child, current)

        append_node(json.loads(sourcemap.read_text()))
        text += "return nodes[1] end\nverifyStartup(buildTree, factories)\n"
        runner = Path(temporary) / "runner.luau"
        runner.write_text(text)
        subprocess.run([luau, str(runner)], cwd=ROOT, check=True)


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--luau", default="luau")
    parser.add_argument("--rojo", default="rojo")
    parser.add_argument("--luau-compile", help="Optionally syntax-check every production script")
    args = parser.parse_args()
    if args.luau_compile:
        sources = sorted(str(path) for path in (ROOT / "src").rglob("*.luau"))
        subprocess.run([args.luau_compile, "--null", *sources], cwd=ROOT, check=True)
    for test in ("module-loader", "ui-loader"):
        subprocess.run([args.luau, f"tests/{test}.luau"], cwd=ROOT, check=True)
    suites = {
        "players-manager.luau": {
            "loadManager": "src/server/Game/PlayersManager/init.luau",
            "loadNameTags": "src/server/Game/PlayersManager/NameTags.luau",
        },
        "cmdr.luau": {
            "loadConfig": "src/server/Cmdr/Config.luau",
            "loadService": "src/server/Game/CmdrService.luau",
            "loadController": "src/shared/Modules/Client/CmdrController.luau",
            "loadPing": "src/server/Cmdr/Commands/Ping.luau",
            "loadPingServer": "src/server/Cmdr/Commands/PingServer.luau",
        },
        "window-manager.luau": {"loadWindowManager": "src/ui/WindowManager/init.luau"},
        "hud-layout.luau": {"loadHudLayout": "src/ui/Helpers/HudLayout.luau"},
        "sound-cues.luau": {"loadRoundSoundCues": "src/shared/Modules/Client/Helpers/RoundSoundCues.luau"},
        "sandbox-startup.luau": {
            "loadHud": "src/ui/HUD/BuildBattleHud.luau",
            "loadSandbox": "src/shared/Modules/Client/SandboxController.luau",
            "loadEffects": "src/shared/Modules/Client/BuildEffectsController.luau",
        },
        "context-action-utility.luau": {
            "loadContextActionUtility": "src/shared/Modules/Client/Helpers/ContextActionUtility/init.luau",
            "loadTouchButtons": "src/shared/Modules/Client/Helpers/ContextActionUtility/TouchButtons.luau",
            "loadTouchLayout": "src/shared/Modules/Client/Helpers/ContextActionUtility/TouchLayout.luau",
        },
        "base-data-ui.luau": {
            "loadData": "src/shared/Data/init.luau",
            "loadConfig": "src/shared/Config.luau",
            "loadTemplate": "src/shared/Data/Template.luau",
            "loadBadges": "src/shared/Modules/Badges.luau",
            "loadCurrency": "src/ui/Currency.luau",
        },
        "build-battle.luau": {
            "loadRules": "src/shared/BuildBattle/Rules.luau",
            "loadBattleConfig": "src/shared/BuildBattle/Config.luau",
            "loadThemes": "src/shared/BuildBattle/Themes.luau",
            "loadVoting": "src/server/Game/RoundService/Voting.luau",
            "loadRateLimiter": "src/server/Game/BuildService/RateLimiter.luau",
            "loadBuildService": "src/server/Game/BuildService/init.luau",
            "loadRoundService": "src/server/Game/RoundService/init.luau",
            "loadWinsService": "src/server/Game/WinsService.luau",
        },
        "build-preview.luau": {
            "loadHoldPlacement": "src/shared/Modules/Client/BuildController/HoldPlacement.luau",
            "loadAim": "src/shared/Modules/Client/BuildController/Aim.luau",
            "loadPreview": "src/shared/Modules/Client/BuildController/Preview.luau",
            "loadBlockVisuals": "src/shared/Modules/Client/BuildController/BlockVisuals.luau",
            "loadBlockEffects": "src/shared/Modules/Client/BuildController/BlockEffects.luau",
            "loadEffectsController": "src/shared/Modules/Client/BuildEffectsController.luau",
            "loadBuildController": "src/shared/Modules/Client/BuildController/init.luau",
        },
        "auto-place.luau": {
            "loadHoldPlacement": "src/shared/Modules/Client/BuildController/HoldPlacement.luau",
            "loadPlacementInput": "src/shared/Modules/Client/BuildController/PlacementInput.luau",
            "loadBuildController": "src/shared/Modules/Client/BuildController/init.luau",
        },
    }
    for test, sources in suites.items():
        run_generated(args.luau, sources, test)
    startup(args.luau, args.rojo)
    print("All foundation checks passed.")


if __name__ == "__main__":
    main()
