"""Read-only Windows Installer layout/shortcut regression test.

Opens the compiled MSI with IGNOREMACHINESTATE and uses the real MSI costing
engine and directory actions. No InstallInitialize/execute/uninstall action is
run, no files/registry/shortcuts are installed, and real products are untouched.
"""
import ctypes
from ctypes import wintypes
import ntpath
from pathlib import Path
import sys

MSI = ctypes.WinDLL("msi")
H = wintypes.UINT
U = wintypes.UINT
W = wintypes.LPCWSTR
OUT = wintypes.LPWSTR
PD = ctypes.POINTER(wintypes.DWORD)
PH = ctypes.POINTER(H)
D = wintypes.DWORD
for name, types in {
    "MsiOpenPackageExW": [W, D, PH],
    "MsiCloseHandle": [H],
    "MsiGetTargetPathW": [H, W, OUT, PD],
    "MsiSetTargetPathW": [H, W, W],
    "MsiSetPropertyW": [H, W, W],
    "MsiDoActionW": [H, W],
    "MsiEvaluateConditionW": [H, W],
    "MsiOpenDatabaseW": [W, W, PH],
    "MsiDatabaseOpenViewW": [H, W, PH],
    "MsiViewExecute": [H, H],
    "MsiViewFetch": [H, PH],
    "MsiRecordGetStringW": [H, U, OUT, PD],
}.items():
    f = getattr(MSI, name)
    f.argtypes = types
    f.restype = U

def check(rc, label):
    if rc != 0:
        raise RuntimeError(f"{label}: MSI error {rc}")

def close(handle):
    if handle:
        check(MSI.MsiCloseHandle(handle), "close MSI handle")

def query(msi, sql, columns):
    db, view, record = H(), H(), H()
    rows = []
    check(MSI.MsiOpenDatabaseW(str(msi), None, ctypes.byref(db)), "open MSI read-only")
    try:
        check(MSI.MsiDatabaseOpenViewW(db, sql, ctypes.byref(view)), sql)
        check(MSI.MsiViewExecute(view, 0), "execute query")
        while True:
            code = MSI.MsiViewFetch(view, ctypes.byref(record))
            if code == 259:  # ERROR_NO_MORE_ITEMS
                return rows
            check(code, "fetch row")
            try:
                row = []
                for i in range(1, columns+1):
                    buf = ctypes.create_unicode_buffer(32768)
                    n = D(len(buf))
                    check(MSI.MsiRecordGetStringW(record, i, buf, ctypes.byref(n)), "get column")
                    row.append(buf.value)
                rows.append(row)
            finally:
                close(record)
    finally:
        close(view)
        close(db)

def same(actual, expected, label):
    if ntpath.normcase(ntpath.normpath(actual)) != ntpath.normcase(ntpath.normpath(expected)):
        raise AssertionError(f"{label}: {actual!r} != {expected!r}")

def conditions(msi, quiet=True, props=None):
    session = H()
    check(MSI.MsiOpenPackageExW(str(msi), 1, ctypes.byref(session)), "open isolated package")
    try:
        def set_property(name, value):
            check(MSI.MsiSetPropertyW(session, name, value), name)
        def action(name):
            check(MSI.MsiDoActionW(session, name), name)
        def condition(expr):
            result = MSI.MsiEvaluateConditionW(session, expr)
            if result == 3:
                raise RuntimeError(f"Invalid MSI condition: {expr}")
            return result == 1
        def target(name):
            buf = ctypes.create_unicode_buffer(32768)
            n = D(len(buf))
            check(MSI.MsiGetTargetPathW(session, name, buf, ctypes.byref(n)), "target " + name)
            return buf.value
        def set_target(name, value):
            check(MSI.MsiSetTargetPathW(session, name, value), "set target " + name)
        def normalize():
            if condition(r'NOT Installed AND INSTALLPARENT ~>> "\Nightweave\"'):
                action("UseExistingNightweaveFolder")
            elif condition(r'NOT Installed AND NOT (INSTALLPARENT ~>> "\Nightweave\")'):
                action("CreateNightweaveSubfolder")
        for key, value in (props or {}).items():
            set_property(key, value)
        if condition("NOT Installed AND INSTALLFOLDER AND NOT INSTALLPARENT"):
            action("RememberLegacyPathOption")
        if condition("NOT Installed AND PREVIOUSINSTALLFOLDER AND NOT INSTALLPARENT"):
            action("RememberPreviousInstall")
        for name in ("CostInitialize", "FileCost", "CostFinalize"):
            action(name)
        if quiet:
            normalize()
        yield target, set_target, normalize
    finally:
        close(session)

def verify(msi):
    # Reuse the MSI artifact folder's existing drive; no filesystem creation.
    sample = str(msi.parent.resolve() / "InstallerPathQA")
    examples = [
        ("default", {}, None),
        ("custom parent", {"INSTALLPARENT": sample + r"\Games"}, sample + r"\Games\Nightweave"),
        ("already Nightweave", {"INSTALLPARENT": sample + r"\Games\Nightweave"}, sample + r"\Games\Nightweave"),
        ("case-insensitive leaf", {"INSTALLPARENT": sample + r"\Games\NIGHTWEAVE"}, sample + r"\Games\NIGHTWEAVE"),
        ("similar name is a parent", {"INSTALLPARENT": sample + r"\MyNightweave"}, sample + r"\MyNightweave\Nightweave"),
        ("legacy CLI path", {"INSTALLFOLDER": sample + r"\Legacy"}, sample + r"\Legacy\Nightweave"),
        ("preserve upgrade path", {"PREVIOUSINSTALLFOLDER": sample + r"\Custom\Nightweave"}, sample + r"\Custom\Nightweave"),
        ("legacy upgrade nests", {"PREVIOUSINSTALLFOLDER": sample + r"\OldGames"}, sample + r"\OldGames\Nightweave"),
        ("new parent overrides previous", {"INSTALLPARENT": sample + r"\New", "PREVIOUSINSTALLFOLDER": sample + r"\Old\Nightweave"}, sample + r"\New\Nightweave"),
    ]
    from contextlib import contextmanager
    session = contextmanager(conditions)
    for label, props, expected in examples:
        with session(msi, props=props) as (target, _, _):
            dest = target("INSTALLFOLDER")
            expected = expected or ntpath.join(target("LocalAppDataFolder"), "Programs", "Nightweave")
            same(dest, expected, label)
            print("PASS:", label, dest)
    with session(msi, quiet=False) as (target, set_target, normalize):
        set_target("INSTALLPARENT", sample + r"\UI\Nightweave")
        normalize()
        same(target("INSTALLFOLDER"), sample + r"\UI\Nightweave", "UI already game folder")
        set_target("INSTALLPARENT", sample + r"\UI2")
        normalize()
        same(target("INSTALLFOLDER"), sample + r"\UI2\Nightweave", "UI Back and reselect")
        print("PASS: real MSI UI retarget twice")
    assert query(msi, "SELECT `Value` FROM `Property` WHERE `Property`='WIXUI_INSTALLDIR'", 1) == [["INSTALLPARENT"]]
    parent = query(msi, "SELECT `Directory_Parent` FROM `Directory` WHERE `Directory`='INSTALLFOLDER'", 1)
    assert parent == [["INSTALLPARENT"]]
    label = query(msi, "SELECT `Text` FROM `Control` WHERE `Dialog_`='InstallDirDlg' AND `Control`='FolderLabel'", 1)[0][0]
    assert "parent folder" in label and "Nightweave subfolder" in label
    preview = query(msi, "SELECT `Text` FROM `Control` WHERE `Dialog_`='VerifyReadyDlg' AND `Control`='InstallText'", 1)[0][0]
    assert "[INSTALLFOLDER]" in preview
    event_rows = query(msi, "SELECT `Event`,`Argument`,`Ordering` FROM `ControlEvent` WHERE `Dialog_`='InstallDirDlg' AND `Control_`='Next'", 3)
    assert ["DoAction", "UseExistingNightweaveFolder", "3"] in event_rows
    assert ["DoAction", "CreateNightweaveSubfolder", "3"] in event_rows
    assert ["NewDialog", "VerifyReadyDlg", "4"] in event_rows
    icon, target, workdir = query(msi, "SELECT `Icon_`,`Target`,`WkDir` FROM `Shortcut` WHERE `Shortcut`='NightweaveStart'", 3)[0]
    ver = query(msi, "SELECT `Value` FROM `Property` WHERE `Property`='ProductVersion'", 1)[0][0]
    assert (icon, target, workdir) == (f"NightweaveIcon_{ver}.ico", "[#GameExe]", "INSTALLFOLDER")
    print("PASS: visible chooser, final-path preview and versioned shortcut icon")

if __name__ == "__main__":
    if len(sys.argv) != 2:
        raise SystemExit("usage: verify_layout.py <installer.msi>")
    verify(Path(sys.argv[1]).resolve(strict=True))
