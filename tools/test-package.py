"""Launch the extracted desktop game using a disposable profile on this host."""
import argparse
import json
import os
import platform
import re
import shutil
import subprocess
from pathlib import Path
from tempfile import TemporaryDirectory
from zipfile import ZipFile

TOOLS = Path(__file__).resolve().parent
EXECUTABLES = {
    "Linux": "Skybolt.x86_64",
    "Windows": "Skybolt.exe",
    "Darwin": "Skybolt Island Rush.app/Contents/MacOS/Skybolt Island Rush",
}


def smoke(archive, work, host):
    exe = work / EXECUTABLES[host]
    with ZipFile(archive) as release:
        for entry in release.infolist():
            extracted = Path(release.extract(entry, work))
            # zipfile omits executable bits on the app and its Mac library.
            if host != "Windows" and (entry.external_attr >> 16) & 0o111:
                extracted.chmod(0o755)
    data = work / "data"
    env = dict(os.environ, HOME=str(work), XDG_DATA_HOME=str(data), APPDATA=str(data),
               XDG_CACHE_HOME=str(work / "cache"), XDG_CONFIG_HOME=str(work / "config"))
    mac = host == "Darwin"
    if mac:
        # Godot looks beside the executable for override.cfg. Leave the signed
        # bundle intact and confirm the real main scene opens on a fresh HOME.
        profile = work / "Library/Application Support/Godot/app_userdata/Skybolt Island Rush"
    else:
        profile = data / "SkyboltSmoke"
        probe = work / "desktop-smoke.gd"
        shutil.copyfile(TOOLS / "desktop-smoke.gd", probe)
        (work / "override.cfg").write_text(
            '[application]\nconfig/use_custom_user_dir=true\nconfig/custom_user_dir_name="SkyboltSmoke"\n'
            f'[autoload]\nDesktopSmoke="{probe.as_posix()}"\n', encoding="utf-8")
    profile.mkdir(parents=True)
    save = profile / "skybolt_v2.json"
    save.write_text('{"version":2,"muted":true,"route":1248}', encoding="utf-8")
    log = work / "smoke.log"
    command = [str(exe), "--headless", "--quit-after", "150", "--log-file", str(log)]
    if mac:
        command.append("--verbose")
    try:
        result = subprocess.run(command, cwd=work, env=env, capture_output=True, timeout=180)
    except subprocess.TimeoutExpired:
        raise SystemExit("Skybolt did not finish its smoke run within 180 seconds")
    output = (result.stdout + result.stderr + (log.read_bytes() if log.exists() else b"")).decode(
        "utf-8", errors="replace")
    errors = dict.fromkeys(line for line in output.splitlines()
                           if re.search(r"ERROR:|panicked at|FATAL:", line, re.I))
    if result.returncode or errors:
        raise SystemExit(f"Skybolt failed ({result.returncode})\n" + ("\n".join(errors) or output[-2000:]))
    if mac:
        if "Initialize godot-rust" not in output or "Completed load for: 'res://main.tscn'" not in output:
            raise SystemExit("Missing Rust or main scene startup marker")
        if "discoveries" not in json.loads(save.read_text(encoding="utf-8")):
            raise SystemExit("The game did not initialise the test profile")
        print("macOS release opened the lobby with Rust loaded")
    else:
        marker = profile / "smoke-result.txt"
        if not marker.exists() or marker.read_text().strip() != "all modes passed":
            raise SystemExit("Missing four-mode success marker\n" + output[-2000:])
        print(f"{host} release ran all four modes with Rust loaded")


if __name__ == "__main__":
    system = platform.system()
    if system not in EXECUTABLES:
        raise SystemExit(f"Unsupported desktop platform: {system}")
    target = "macOS" if system == "Darwin" else system
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("archive", nargs="?", type=Path, default=TOOLS.parent / f"build/Skybolt-{target}.zip")
    args = parser.parse_args()
    with TemporaryDirectory(prefix="skybolt-smoke-") as directory:
        smoke(args.archive, Path(directory).resolve(), system)
