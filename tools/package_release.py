"""Offline release build with an already installed official Godot 4.8 editor and templates."""
import argparse
import hashlib
import os
import pathlib
import re
import subprocess
import sys
import shutil
import json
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


def build(editor, output, tag, wix=None):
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
    for script in ("release_updates_qa.gd", "encounter_rules_qa.gd", "artillery_balance_qa.gd", "r7_class_qa.gd", "r7_gameplay_qa.gd", "r8_identity_qa.gd", "r9_qa.gd", "r9_description_qa.gd", "r10_qa.gd", "r11_motion_qa.gd", "r12_gameplay_qa.gd", "sfx_r5_qa.gd", "r13_audio_qa.gd", "r14_combat_terms_qa.gd", "r15_reviewed_audio_qa.gd", "r16_forward_launch_qa.gd"):
        run(prefix + ["--script", f"res://tests/{script}"])
    run(prefix + ["--script", "res://tests/art_upgrade_integration_qa.gd", "--", "--assets"])
    run([sys.executable, ROOT / "tests/run_latency_pair.py", "--godot", editor, "--output", output / "latency-qa", "--delay-ms", "90"], 90)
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
    # Bootstrap uses the exact official Godot export executable; the PCK is
    # a small, independent project and only loads verified release game packs.
    stage = output / "bootstrap-project"
    stage.mkdir()
    boot = stage / "nw_bootstrap"
    boot.mkdir()
    boot_src = ROOT / "tools/portable_bootstrap"
    for name in ("start.gd", "start.tscn"):
        shutil.copyfile(boot_src / name, boot / name)
    digest = hashlib.sha256(versioned_pack.read_bytes()).hexdigest()
    (boot / "base.json").write_text(json.dumps({"version": tag[1:], "size": versioned_pack.stat().st_size, "sha256": digest}), encoding="utf-8")
    config = (ROOT / "project.godot").read_text(encoding="utf-8-sig")
    config = config.replace('run/main_scene="res://main.tscn"', 'run/main_scene="res://nw_bootstrap/start.tscn"')
    art = stage / "art"
    art.mkdir()
    for name in ("mark.svg", "nightweave.ico"):
        shutil.copyfile(ROOT / "art" / name, art / name)
    (stage / "project.godot").write_text(config, encoding="utf-8")
    preset = (ROOT / "export_presets.cfg").read_text(encoding="utf-8-sig").replace('include_filter="*.ico"','include_filter="*.ico,*.json"')
    (stage / "export_presets.cfg").write_text(preset, encoding="utf-8")
    portable = output / "portable"
    portable.mkdir()
    shutil.copyfile(exe, portable / GAME_EXE)
    shutil.copyfile(versioned_pack, portable / versioned_pack.name)
    bootstrap = portable / "Nightweave-Visual.pck"
    run([editor, "--headless", "--path", stage, "--import"], 120)
    run([editor, "--headless", "--path", stage, "--export-pack", "Windows Desktop", bootstrap], 120)
    if os.name == "nt":
        result = run([portable / GAME_EXE, "--headless", "--quit-after", "100", "--", "--nw-offline"])
        if "NIGHTWEAVE_BOOTSTRAP_START " + tag[1:] not in result:
            raise RuntimeError("Portable bootstrap did not start game")
    versioned_pack.with_suffix(".pck.sha256").write_text(f"{digest}  {versioned_pack.name}\n", encoding="ascii")
    if wix:
        installer = output / f"Nightweave-{tag}-Setup.msi"
        run([wix, "build", ROOT/"tools/installer/Nightweave.wxs", "-arch", "x64",
             "-ext", "WixToolset.UI.wixext", "-loc", ROOT/"tools/installer/Nightweave.en-us.wxl", "-d", "Version="+tag[1:], "-d", f"Payload={portable}", "-d", f"Root={ROOT}", "-o", installer], 300)
        if installer.read_bytes()[:8] != bytes.fromhex("d0cf11e0a1b11ae1"): raise RuntimeError("Not a Windows Installer database")
        if os.name == "nt":
            run([sys.executable, ROOT / "tools/installer/verify_layout.py", installer], 180)
        installer.with_suffix(".msi.sha256").write_text(f"{hashlib.sha256(installer.read_bytes()).hexdigest()}  {installer.name}\n", encoding="ascii")
    assets = [(portable / GAME_EXE, GAME_EXE), (bootstrap, bootstrap.name),
              (versioned_pack, versioned_pack.name), (ROOT / "README.md", "README_RU.txt"),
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
    parser.add_argument("--wix", type=pathlib.Path)
    args = parser.parse_args()
    version = release_tag()
    if args.tag and args.tag != version: sys.exit("Tag and game version differ")
    if args.version_only:
        print(version)
    elif args.editor is None or args.output is None:
        parser.error("--editor and --output are required")
    else:
        build(args.editor, args.output.resolve(), version, args.wix)
