"""Local Sixtrack checks and Linux exports. See 'make help'."""
import argparse
import csv
import os
from pathlib import Path
import re
import shlex
import shutil
import subprocess
import sys
import tempfile
import time
from concurrent.futures import ThreadPoolExecutor

ROOT = Path(__file__).resolve().parents[1]
BUILD = ROOT / "build"
STEAM = Path.home() / ".local/share/Steam/steamapps/common/Godot Engine/godot.x11.opt.tools.64"
# Parts of tests/run.gd. The bot trials take the longest, so each gets a process.
BOTS = ("pulse", "saber", "lance")
PACE = ("pace-standard", "pace-classic")
COMBAT = ("core", *BOTS, *PACE)
SUITES = {
    "core": "Combat failures: 0",
    "lint": "Lint failures: 0",
    "open_stage": "Open Stage failures: 0",
    "phosphor": "Phosphor failures: 0",
    "score": "Score failures: 0",
    "session": "Session failures: 0",
    "weapon_lab": "Weapon Lab failures: 0",
    "video": "Video settings failures: 0",
}


def prepare(work):
    binary = os.getenv("GODOT") or shutil.which("godot") or str(STEAM)
    found = shutil.which(binary)
    if not found:
        raise RuntimeError("Install Godot 4.8 or set GODOT to the editor executable.")
    editor = Path(found).resolve()
    data = Path(os.getenv("XDG_DATA_HOME") or Path.home() / ".local/share") / "godot"
    # Steam's self-contained editor ignores XDG paths and writes beside the binary.
    portable = editor.parent / "editor_data"
    if portable.is_dir() or (editor.parent / "_sc_").exists():
        data = portable
        editor = Path(shutil.copy(editor, work / "godot"))

    templates = data / "export_templates"
    if templates.is_dir():
        (work / "editor/godot").mkdir(parents=True)
        (work / "editor/godot/export_templates").symlink_to(templates)
    os.environ.update(XDG_CONFIG_HOME=str(work / "config"), XDG_CACHE_HOME=str(work / "cache"),
                      XDG_RUNTIME_DIR=str(work))
    for key in ("DISPLAY", "WAYLAND_DISPLAY", "WAYLAND_SOCKET", "DBUS_SESSION_BUS_ADDRESS"):
        os.environ.pop(key, None)
    BUILD.mkdir(exist_ok=True)
    if not (BUILD / ".gdignore").exists():
        (BUILD / ".gdignore").touch()
    return editor


def virtual_display(work, command, env):
    """Never fall back to the desktop. Use a fresh X server for each check."""
    if shutil.which("xvfb-run") and shutil.which("xauth"):
        return ["xvfb-run", "-a", "-s", "-screen 0 2048x1200x24", *command]
    if not all(shutil.which(tool) for tool in ("kwin_wayland", "Xwayland", "dbus-run-session")):
        raise RuntimeError("Rendering requires xvfb-run and xauth, or KWin with Xwayland and dbus-run-session.")

    # Keep the virtual compositor separate from desktop services and shortcuts.
    env.update(KWIN_COMPOSE="Q", LIBGL_ALWAYS_SOFTWARE="1", XWAYLAND_NO_GLAMOR="1")
    lavapipe = "/usr/share/vulkan/icd.d/lvp_icd.json"
    if Path(lavapipe).exists():
        env.setdefault("VK_DRIVER_FILES", lavapipe)
    bus = work / "session.conf"
    bus.write_text("""<busconfig>
      <type>session</type><listen>unix:tmpdir=/tmp</listen>
      <policy context="default">
        <allow send_destination="*"/><allow receive_sender="*"/><allow own="*"/>
      </policy>
    </busconfig>""")
    session = work / "session.sh"
    # KWin may exit successfully even if its child failed.
    session.write_text('#!/bin/sh\nset -eu\ntest -n "$DISPLAY"\n' + shlex.join(command) +
                       '\necho "Virtual display check complete"\n')
    session.chmod(0o700)
    return ["dbus-run-session", f"--config-file={bus}", "--", "kwin_wayland", "--virtual", "--xwayland",
            "--no-lockscreen", "--no-global-shortcuts", "--no-kactivities",
            "--width", "2048", "--height", "1200", "--socket", "sixtrack",
            "--exit-with-session", str(session)]


def run(work, name, binary, *args, graphical=False, expect=None):
    start = time.monotonic()
    flags = ["--display-driver", "x11", "--audio-driver", "Dummy"] if graphical else ["--headless"]
    command = [str(binary), *flags, *args]
    data = "editor" if name in ("import", "export") else name
    env = dict(os.environ, XDG_DATA_HOME=str(work / data))
    if graphical:
        command = virtual_display(work, command, env)
    label = f"combat ({name})" if name in COMBAT else name
    print(f"Running {label}…", flush=True)
    result = subprocess.run(["timeout", "-k", "10s", "5m", *command], env=env,
                            stdout=subprocess.PIPE, stderr=subprocess.STDOUT, text=True)
    log = result.stdout
    # Godot can report errors with a zero exit status, including a broken project.binary.
    if (result.returncode or re.search(r"\b(ERROR|FAIL):", log)
            or (expect and expect not in log)
            or (command[0] == "dbus-run-session" and "Virtual display check complete" not in log)):
        print(log, file=sys.stderr)
        raise RuntimeError(f"{label} failed (exit {result.returncode}).")
    for line in log.splitlines():
        if "seeded runs:" in line or " median " in line or line.startswith(("BENCH ", "Weapon Lab: ")):
            print(line)
    print(f"Finished {label} ({time.monotonic() - start:.1f}s)", flush=True)


def publish(path):
    # Copy across filesystems first. Rename only a complete file on the target volume.
    with tempfile.TemporaryDirectory(dir=BUILD) as staging:
        staged = Path(shutil.copy(path, staging))
        staged.replace(BUILD / path.name)
    print(f"Updated build/{path.name}")


def weapons(work, binary):
    path = work / "Sixtrack-weapons.csv"
    run(work, "weapons", binary, "--", f"--weapon-csv={path}",
        expect="Weapon Lab: 672 trials, 0 timeouts.")
    with path.open(newline="") as file:
        rows = list(csv.DictReader(file))
    trials = {(r["loadout"], r["focus"], r["trigger"], r["stage"]) for r in rows}
    if len(rows) != 672 or len(trials) != 672 or any(r["targets_left"] != "0" for r in rows):
        raise RuntimeError("Expected 672 unique, completed Weapon Lab trials.")
    return path


def captures(work, binary):
    folder = work / "screens"
    folder.mkdir()
    run(work, "captures", binary, "--", f"--capture={folder}", graphical=True)
    images = list(folder.glob("*.png"))
    required = {"home", "stacked", "stacked_reduced", "specialists_reduced"}
    if not required.issubset({image.stem for image in images}):
        raise RuntimeError("Missing menu, combat or reduced-effects capture.")
    for image in images:
        with image.open("rb") as file:
            if file.read(8) != b"\x89PNG\r\n\x1a\n":
                raise RuntimeError(f"Invalid PNG: {image.name}")
            file.seek(-8, os.SEEK_END)
            if file.read(4) != b"IEND":
                raise RuntimeError(f"Incomplete PNG: {image.name}")
    print(f"Checked {len(images)} PNG captures.")
    if os.getenv("KEEP_CAPTURES") == "1":
        saved = Path(tempfile.mkdtemp(prefix="sixtrack-")) / "screens"
        folder.rename(saved)
        print(f"Saved captures in {saved}")


def workflow(work, target):
    editor = prepare(work)
    quick = ["lint", "core", "open_stage", "phosphor", "session"]
    if target == "playtest":
        suites = quick
        for extra in os.getenv("EXTRA", "").split():
            if extra not in ("score", "weapon_lab", "video"):
                raise RuntimeError(f"Unknown extra suite: {extra}")
            if extra not in suites:
                suites.append(extra)
    elif target == "balance":
        suites = [*COMBAT]
    elif target == "visual":
        suites = ["video"]
    else:
        suites = [*quick, *BOTS, "weapon_lab"]
        if target == "release":
            suites += [*PACE, "video"]
        suites.append("score")

    def test(name):
        combat = name in COMBAT
        script = "run" if combat else name
        args = ["--", f"--part={name}"] if combat else []
        run(work, name, editor, "--script", f"tests/{script}.gd", *args,
            graphical=name == "video", expect=SUITES["core" if combat else name])

    run(work, "import", editor, "--import")
    # Only the independent test processes overlap. Each has its own save directory.
    # Leave half the cores free. The audio and video suites wait on real time.
    with ThreadPoolExecutor(max_workers=max(2, min(8, (os.cpu_count() or 2) // 2))) as pool:
        list(pool.map(test, suites))
    if target == "balance":
        publish(weapons(work, editor))
    elif target == "visual":
        captures(work, editor)
    elif target in ("playtest", "release"):
        candidate = work / "Sixtrack.x86_64"
        run(work, "export", editor, "--export-release", "Linux", str(candidate))
        run(work, "startup", candidate, "--quit-after", "120", expect="Godot Engine")
        if target == "release":
            weapons(work, candidate)
            captures(work, candidate)
            run(work, "benchmark", candidate, "--resolution", "1920x1080", "--", "--benchmark",
                graphical=True, expect="BENCH ")
        publish(candidate)


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("target", choices=["playtest", "test", "balance", "visual", "release"])
    target = parser.parse_args().target
    os.chdir(ROOT)
    start = time.monotonic()
    try:
        with tempfile.TemporaryDirectory(prefix="sixtrack-") as directory:
            workflow(Path(directory), target)
    except (OSError, RuntimeError, KeyError, csv.Error) as error:
        sys.exit(f"Sixtrack: {error}")
    print(f"Passed {target} in {time.monotonic() - start:.1f}s")
