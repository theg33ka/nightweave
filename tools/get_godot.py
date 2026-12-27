"""Install the pinned official Windows x64 editor and minimal export templates for CI."""
import argparse
import hashlib
import pathlib
import tempfile
import urllib.request
import zipfile
import os
import shutil
import sys

VERSION = "4.8-stable"
BASE = "https://github.com/godotengine/godot-builds/releases/download/" + VERSION + "/"
EDITOR = "Godot_v4.8-stable_win64.exe.zip"
TEMPLATES = "Godot_v4.8-stable_export_templates.tpz"
HASHES = {
    EDITOR: "a7e86c1dcbf8a1846f5f26c3d35a2bdd222459b5fc74c52f13f4422941e38001",
    TEMPLATES: "b8469c093e25fab3b78c8e3e12474cd962550116ba363eac7bb83adc9c730c78",
}


def fetch(name, cache):
    path = cache / name
    # Temp is dedicated to this job; do not modify any existing user files.
    with urllib.request.urlopen(BASE + name, timeout=120) as res, path.open("xb") as out:
        shutil.copyfileobj(res, out, length=4 * 1024 * 1024)
    with path.open("rb") as stream:
        if hashlib.file_digest(stream, "sha256").hexdigest() != HASHES[name]:
            raise RuntimeError("Official asset digest mismatch: " + name)
    return path


def extract_one(archive, name, to):
    with archive.open(name) as src, to.open("xb") as dest:
        shutil.copyfileobj(src, dest)


def main():
    if os.name != "nt":
        raise RuntimeError("Use the Windows x64 CI runner")
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("dest", type=pathlib.Path, help="new directory for the official editor")
    dest = parser.parse_args().dest
    dest.mkdir(parents=True, exist_ok=False)
    templates = pathlib.Path(os.environ["APPDATA"]) / "Godot" / "export_templates" / "4.8.stable"
    templates.mkdir(parents=True, exist_ok=True)
    with tempfile.TemporaryDirectory() as tmp:
        with zipfile.ZipFile(fetch(EDITOR, pathlib.Path(tmp))) as z:
            for n in ("Godot_v4.8-stable_win64.exe", "Godot_v4.8-stable_win64_console.exe"):
                extract_one(z, n, dest / n)
        with zipfile.ZipFile(fetch(TEMPLATES, pathlib.Path(tmp))) as z:
            for n in ("windows_release_x86_64.exe", "windows_release_x86_64_console.exe", "version.txt"):
                extract_one(z, "templates/" + n, templates / n)


if __name__ == "__main__":
    main()
