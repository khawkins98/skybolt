"""Check CPU types and embedded game content for the three Skybolt desktop releases."""
import argparse
import json
import re
from pathlib import Path
from struct import unpack_from
from zipfile import ZIP_DEFLATED, ZipFile

BUILD = Path(__file__).resolve().parents[1] / "build"


# Godot exports a signed app bundle on macOS and loose libraries on Windows
# and Linux. The game archive must always include the matching library.
BINARIES = {
    "Linux": ("linux/Skybolt.x86_64", "libskybolt_godot.so"),
    "Windows": ("windows/Skybolt.exe", "skybolt_godot.dll"),
    "macOS": ("Skybolt-macOS.zip", "libskybolt_godot.dylib"),
}


def package(target):
    artifact, library = BINARIES[target]
    app = BUILD / artifact
    assert app.stat().st_mtime_ns >= (BUILD / "start-export").stat().st_mtime_ns, app
    assert app.stat().st_size > 20_000_000, app
    mac = target == "macOS"
    with ZipFile(BUILD / f"Skybolt-{target}.zip", "a" if mac else "w", ZIP_DEFLATED) as archive:
        if not mac:
            binary = app.with_name(library)
            assert binary.read_bytes() == (BUILD.parent / "godot/native/bin" / library).read_bytes(), binary
            archive.write(app, app.name)
            archive.write(binary, library)
        archive.write(BUILD.parent / "godot/assets/credits.txt", "credits.txt")
        archive.write(BUILD.parent / "docs/desktop.md", "Play guide.txt")


def verify_architecture(target, binary):
    if target == "macOS":
        magic, count = unpack_from(">2I", binary)
        assert magic == 0xCAFEBABE and count == 2, target
        arches = {unpack_from(">I", binary, 8 + 20 * i)[0] for i in range(count)}
        assert arches == {0x0100000C, 0x01000007}, target  # Apple silicon and Intel
    elif target == "Windows":
        header = unpack_from("<I", binary, 0x3C)[0]
        assert binary[header:header + 6] == b"PE\0\0\x64\x86", target
    else:
        assert binary.startswith(b"\x7fELF\x02") and unpack_from("<H", binary, 18)[0] == 62, target


def verify_extension(target, plugin):
    verify_architecture(target, plugin)
    if target != "macOS":
        assert b"gdext_rust_init" in plugin, target
        return
    # Godot can write a ZIP even when an Intel library lacked header space
    # for LC_CODE_SIGNATURE. Check for the signature command in each slice.
    for index in range(2):
        cpu, _, offset, size, _ = unpack_from(">5I", plugin, 8 + 20 * index)
        image = plugin[offset:offset + size]
        assert b"gdext_rust_init" in image, (target, cpu)
        command = 32  # sizeof(mach_header_64)
        for _ in range(unpack_from("<I", image, 16)[0]):
            kind, length = unpack_from("<II", image, command)
            if kind == 0x1D:
                start, length = unpack_from("<II", image, command + 8)
                assert length and start + length <= size, (target, cpu)
                break
            command += length
        else:
            raise AssertionError(f"Missing library signature for macOS CPU {cpu:#x}")


def verify(target):
    with ZipFile(BUILD / f"Skybolt-{target}.zip") as archive:
        assert archive.testzip() is None, target
        assert {"credits.txt", "Play guide.txt"}.issubset(archive.namelist()), target
        artifact, library = BINARIES[target]
        if target == "macOS":
            prefix = "Skybolt Island Rush.app/Contents/"
            exe = archive.read(prefix + "MacOS/Skybolt Island Rush")
            plugin = archive.read(prefix + "Frameworks/" + library)
            pack = archive.read(prefix + "Resources/Skybolt Island Rush.pck")
        else:
            exe = archive.read(Path(artifact).name)
            plugin = archive.read(library)
            assert exe[-4:] == b"GDPC", target
            size = unpack_from("<Q", exe, len(exe) - 12)[0]
            pack = exe[-size - 12:-12]
        verify_architecture(target, exe)
        verify_extension(target, plugin)
        assert pack[:4] == b"GDPC" and unpack_from("<2I", pack, 8) == (4, 8), target
        for path in (b".godot/extension_list.cfg", b"native/skybolt.gdextension", b"scenario.gdc", b"track.gdc",
                     b"assets/bank.json", b"assets/visuals.json", b"assets/words/ship.wav",
                     b"lessons/tiles.gdc", b"lessons/maths.gdc", b"lessons/english.gdc",
                     b"lessons/science.gdc", b"main.gdc", b"journal.gdc", b"profile.gdc", b"actors.gdc",
                     b"world.gdc", b"match.gdc", b"workshop.gdc", b"workbench.gdc", b"world/harvest.gdc",
                     b"halls/round.gdc", b"halls/stage.gdc", b"halls/plan.gdc", b"halls/view.gdc",
                     b"audio/halls.mp3", b"audio/halls_exit.mp3",
                     b"halls/joinery.gdc", b"halls/curios.gdc", b"halls/hud.gdc",
                     b"halls/shifts.gdc", b"halls/battle.gdc", b"halls/cupboard.gdc",
                     b"halls/finds.gdc", b"halls/villagers.gdc", b"halls/guest_models.gdc", b"halls/guests.gdc",
                     b"field_cover.gdc", b"cover_view.gdc", b"audio/welcome.mp3", b"assets/hero.webp"):
            assert path in pack, (target, path)
        assets = BUILD.parent / "godot/assets"
        manifest = assets / "questions/manifest.json"
        assert b"assets/questions/manifest.json" in pack, target
        prompts = json.loads(manifest.read_text(encoding="utf-8"))
        items = [q for name in ("bank.json", "visuals.json")
                 for q in json.loads((assets / name).read_text(encoding="utf-8"))]
        assert prompts == {q["id"]: q["prompt"] for q in items}, (target, "missing or stale narration")
        recordings = {"questions": set(prompts), "blends": {q["target"] for q in items if "tiles" in q}}
        # Scan the pack once for the complete library of speech assets.
        packed_audio = set(re.findall(rb"assets/(?:questions|blends|words)/[a-z0-9-]+\.(?:mp3|wav)", pack))
        assert b"narration/index.json" in pack, target
        index = json.loads((assets.parent / "narration/index.json").read_text(encoding="utf-8"))
        packed_lines = set(re.findall(rb"narration/([a-z0-9_-]+\.mp3)", pack))
        for filename in set(index.values()):
            assert filename.encode() in packed_lines, (target, filename)
        for folder, names in recordings.items():
            assert names == {p.stem for p in (assets / folder).glob("*.mp3")}, (target, folder)
            for name in names:
                path = f"assets/{folder}/{name}.mp3"
                assert path.encode() in packed_audio, (target, path)
        for word in (assets / "words").glob("*.wav"):
            assert f"assets/words/{word.name}".encode() in packed_audio, (target, word.name)
        assert b"tests/" not in pack, target
        print(f"{target} passed. Godot 4.8 game pack is {len(pack):,} bytes.")


if __name__ == "__main__":
    if not __debug__:
        raise SystemExit("Package checks need Python assertions enabled")
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--package", action="store_true", help="Archive fresh exports before checking")
    parser.add_argument("platforms", nargs="*", metavar="PLATFORM", help=", ".join(BINARIES))
    args = parser.parse_args()
    for platform in args.platforms or BINARIES:
        if platform not in BINARIES:
            parser.error(f"Unknown desktop platform: {platform}")
        if args.package:
            package(platform)
        verify(platform)
