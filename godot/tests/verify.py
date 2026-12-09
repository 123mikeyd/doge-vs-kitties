"""Portable, bounded verification of this checkout; Python 3 standard library only."""
from pathlib import Path
import argparse
import os
import shutil
import subprocess
import sys

ROOT = Path(__file__).resolve().parents[1]
TESTS = (
    "terrain_test", "simulation_test", "weapons_test", "match_test",
    "scene_test", "seed_test", "material_test", "seed_scene_test",
    "seed_input_test", "seed_rules_test", "landscape_test",
    "landscape_input_test", "density_test", "density_match_test",
    "density_corpus_test", "density_input_test",
)


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--render", action="store_true",
                        help="also capture real gameplay and run native-render input checks (requires a display)")
    args = parser.parse_args()
    engine = os.environ.get("GODOT") or shutil.which("godot") or shutil.which("godot4")
    if not engine:
        parser.error("Set GODOT to a Godot 4.7.2 executable, or put godot/godot4 on PATH.")
    evidence = ROOT / "evidence"
    evidence.mkdir(exist_ok=True)

    def run(label, arguments, require_pass=False):
        try:
            result = subprocess.run([engine, "--path", str(ROOT)] + arguments,
                                    capture_output=True, text=True, encoding="utf-8",
                                    errors="replace", timeout=240)
        except subprocess.TimeoutExpired as exc:
            (evidence / (label + ".log")).write_text(str(exc), encoding="utf-8")
            raise RuntimeError(label + " timed out") from exc
        text = result.stdout + result.stderr
        (evidence / (label + ".log")).write_text(text, encoding="utf-8")
        if (result.returncode or "SCRIPT ERROR" in text or "ERROR:" in text
                or "FAIL" in text or (require_pass and "PASS" not in text)):
            print(text)
            raise RuntimeError(label + " failed; see evidence log")
        print("PASS " + label, flush=True)

    run("engine_version", ["--version"])
    run("import", ["--headless", "--editor", "--quit"])
    for test in TESTS:
        run(test, ["--headless", "--script", "res://tests/" + test + ".gd"])
    run("scene_smoke", ["--headless", "--quit-after", "120"])
    if args.render:
        for name in ("menu.png", "gameplay.png"):
            (evidence / name).unlink(missing_ok=True)
        run("render_capture", ["--", "--capture"], require_pass=True)
        for name in ("menu.png", "gameplay.png"):
            path = evidence / name
            if not path.is_file() or path.stat().st_size == 0:
                raise RuntimeError("Missing fresh render: " + name)
        run("native_input", ["--script", "res://tests/density_input_test.gd"], require_pass=True)
    print(f"PASS {len(TESTS)} suites; import and main-scene smoke; render={args.render}")


if __name__ == "__main__":
    try:
        main()
    except (OSError, RuntimeError) as error:
        print("FAIL " + str(error), file=sys.stderr)
        sys.exit(1)
