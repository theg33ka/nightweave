"""Offline release build with an already installed official Godot 4.8 editor and templates."""
import argparse
import hashlib
import os
import pathlib
import re
import subprocess
import sys
import zipfile

ROOT = pathlib.Path(__file__).resolve().parents[1]
VER_RE = r"(?:0|[1-9][0-9]{0,8})\.(?:0|[1-9][0-9]{0,8})\.(?:0|[1-9][0-9]{0,8})"
GAME_EXE = "Nightweave-Visual.exe"


def release_tag():
    project = (ROOT / "project.godot").read_text(encoding="utf-8-sig")
    match = re.search(r'^config/version="(' + VER_RE + r')"$', project, re.M)
    if not match:
        raise ValueError("project.godot must contain a stable numeric version")
    version = match[1]
    preset = (ROOT / "export_presets.cfg").read_text(encoding="utf-8-sig")
    for field in ("file_version", "product_version"):
        if f'application/{field}="{version}.0"' not in preset:
            raise ValueError(f"{field} in the export preset must match the game version")
    return "v" + version


def run(cmd, limit=180):
    print("+", *map(str, cmd), flush=True)
    r = subprocess.run(cmd, stdout=subprocess.PIPE, stderr=subprocess.STDOUT, timeout=limit)
    output = r.stdout.decode("utf-8", "replace")
    print(output, flush=True)
    if r.returncode or re.search(r"(?m)^(?:SCRIPT ERROR:|ERROR:)", output):
        raise RuntimeError(f"Godot failed (exit {r.returncode})")
    return output


def build(editor, output, tag):
    editor = editor.resolve(strict=True)
    if "4.8.stable.official.6b1d9928d" not in run([editor, "--version"]):
        raise ValueError("Use official Godot 4.8-stable")
    if output.exists():
        raise FileExistsError("Output directory must be new")
    output.mkdir(parents=True)
    payload = output / "payload"
    payload.mkdir()
    prefix = [editor, "--headless", "--path", ROOT]
    run(prefix + ["--import"], 600)
    for script in ("release_updates_qa.gd", "encounter_rules_qa.gd", "r7_class_qa.gd", "r7_gameplay_qa.gd", "r8_identity_qa.gd", "r9_qa.gd", "r9_description_qa.gd", "sfx_r5_qa.gd"):
        run(prefix + ["--script", f"res://tests/{script}"])
    exe = payload / GAME_EXE
    run(prefix + ["--export-release", "Windows Desktop", exe], 600)
    if exe.stat().st_size < 1_000_000 or exe.read_bytes()[:2] != b"MZ":
        raise ValueError("Invalid Windows x64 export")
    if os.name == "nt":
        # The real exported game, not a second run from the editor project.
        run([exe, "--headless", "--quit-after", "5"])
    pack = exe.with_suffix(".pck")
    if not pack.is_file() or pack.read_bytes()[:4] != b"GDPC":
        raise RuntimeError("Standalone PCK missing")
    versioned_pack = output / f"Nightweave-{tag}-game.pck"
    versioned_pack.write_bytes(pack.read_bytes())
    version_file = payload / "version.txt"
    version_file.write_text(tag[1:], encoding="ascii")
    for resource, path in [("engine", exe), ("pack", pack)]:
        (payload / (resource+"_sha.txt")).write_text(hashlib.sha256(path.read_bytes()).hexdigest(), encoding="ascii")
    if os.name == "nt":
        csc = pathlib.Path(os.environ["WINDIR"]) / "Microsoft.NET/Framework64/v4.0.30319/csc.exe"
        launcher = output / "Nightweave-Windows-x64.exe"
        run([csc, "/nologo", "/target:winexe", "/platform:x64", "/optimize+", "/codepage:65001",
             "/r:System.Windows.Forms.dll", "/r:System.Drawing.dll", "/r:System.Web.Extensions.dll",
             f"/out:{launcher}", f"/resource:{exe},engine", f"/resource:{pack},pack",
             f"/resource:{version_file},version", f"/resource:{payload/'engine_sha.txt'},engine_sha",
             f"/resource:{payload/'pack_sha.txt'},pack_sha", ROOT/"tools/Launcher.cs"], 180)
        run([launcher, "--self-test"], 90)
    for artifact in [versioned_pack, output/"Nightweave-Windows-x64.exe"]:
        if artifact.exists():
            artifact.with_suffix(artifact.suffix+".sha256").write_text(f"{hashlib.sha256(artifact.read_bytes()).hexdigest()}  {artifact.name}\n", encoding="ascii")
    assets = [(exe, GAME_EXE), (pack, pack.name), (ROOT / "README.md", "README_RU.txt"),
              (ROOT / "docs/HEROES_RU.md", "HEROES_RU.md"),
              (ROOT / "Licenses/Godot-LICENSE.txt", "Licenses/Godot-LICENSE.txt"),
              (ROOT / "Licenses/Godot-COPYRIGHT.txt", "Licenses/Godot-COPYRIGHT.txt")]
    archive = output / f"Nightweave-{tag}-Windows-x64.zip"
    with zipfile.ZipFile(archive, "x", compression=zipfile.ZIP_DEFLATED, compresslevel=8) as z:
        for path, name in assets:
            info = zipfile.ZipInfo(name, (1980, 1, 1, 0, 0, 0))
            info.compress_type = zipfile.ZIP_DEFLATED
            z.writestr(info, path.read_bytes())
    with zipfile.ZipFile(archive) as z:
        if z.testzip() is not None or z.namelist() != [n for _, n in assets]:
            raise RuntimeError("Archive verification failed")
    with archive.open("rb") as f:
        digest = hashlib.file_digest(f, "sha256").hexdigest()
    archive.with_suffix(".zip.sha256").write_text(f"{digest}  {archive.name}\n", encoding="ascii")
    print("Release package verified:", archive.name, digest)


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--version-only", action="store_true")
    parser.add_argument("--editor", type=pathlib.Path)
    parser.add_argument("--output", type=pathlib.Path)
    parser.add_argument("--tag")
    args = parser.parse_args()
    version = release_tag()
    if args.tag and args.tag != version: sys.exit("Tag and game version differ")
    if args.version_only:
        print(version)
    elif args.editor is None or args.output is None:
        parser.error("--editor and --output are required")
    else:
        build(args.editor, args.output.resolve(), version)
