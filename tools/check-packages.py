"""Check CPU types and embedded game content for the three Skybolt desktop releases."""
import json
import re
from pathlib import Path
from struct import unpack_from
from zipfile import ZipFile

BUILD = Path(__file__).resolve().parents[1] / "build"


def verify(target):
    with ZipFile(BUILD / f"Skybolt-{target}.zip") as archive:
        assert archive.testzip() is None, target
        assert {"credits.txt", "Play guide.txt"}.issubset(archive.namelist()), target
        if target == "macOS":
            prefix = "Skybolt Island Rush.app/Contents/"
            exe = archive.read(prefix + "MacOS/Skybolt Island Rush")
            magic, count = unpack_from(">2I", exe)
            assert magic == 0xCAFEBABE and count == 2, target
            arches = {unpack_from(">I", exe, 8 + 20 * i)[0] for i in range(count)}
            assert arches == {0x0100000C, 0x01000007}, target  # Apple silicon and Intel
            pack = archive.read(prefix + "Resources/Skybolt Island Rush.pck")
        else:
            if target == "Windows":
                exe = archive.read("Skybolt.exe")
                header = unpack_from("<I", exe, 0x3C)[0]
                assert exe[header:header + 6] == b"PE\0\0\x64\x86", target
            else:
                exe = archive.read("Skybolt.x86_64")
                assert exe.startswith(b"\x7fELF\x02") and unpack_from("<H", exe, 18)[0] == 62, target
            assert exe[-4:] == b"GDPC", target
            size = unpack_from("<Q", exe, len(exe) - 12)[0]
            pack = exe[-size - 12:-12]
        assert pack[:4] == b"GDPC" and unpack_from("<2I", pack, 8) == (4, 8), target
        for path in (b"assets/bank.json", b"assets/visuals.json", b"assets/words/ship.wav",
                     b"lessons/tiles.gdc", b"lessons/maths.gdc", b"lessons/english.gdc",
                     b"lessons/science.gdc", b"main.gdc", b"journal.gdc", b"profile.gdc", b"actors.gdc",
                     b"world.gdc", b"match.gdc", b"workshop.gdc", b"workbench.gdc", b"world/harvest.gdc",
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
    for platform in ("Linux", "Windows", "macOS"):
        verify(platform)
