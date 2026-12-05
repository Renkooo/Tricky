"""Install the runner's Godot tools or smoke-test its Tricky release archive."""
import argparse
import os
from pathlib import Path
import re
import shutil
import stat
import subprocess
import tempfile
from zipfile import ZipFile


# Editor download suffix, editor path, export template, archive suffix, packaged executable.
TARGETS = {
    "linux": (
        "linux.x86_64.zip", "{editor}_linux.x86_64",
        "linux_release.x86_64", "Linux_x86_64", "Tricky/Tricky.x86_64",
    ),
    "windows": (
        "win64.exe.zip", "{editor}_win64_console.exe",
        "windows_release_x86_64.exe", "Windows", "Tricky/Tricky.exe",
    ),
    "macos": (
        "macos.universal.zip", "Godot.app/Contents/MacOS/Godot",
        "macos.zip", "Mac", "Tricky.app/Contents/MacOS/Tricky",
    ),
}
STEAM_LIBRARIES = {
    "linux": ("libgodotsteam.linux.template_release.x86_64.so", "libsteam_api.so"),
    "windows": ("libgodotsteam.windows.template_release.x86_64.dll", "steam_api64.dll"),
    "macos": ("libgodotsteam.macos.template_release.universal.dylib", "libsteam_api.dylib"),
}


def project_version():
    config = Path("game/project.godot").read_text(encoding="utf-8")
    match = re.search(r'^config/version="([0-9]+\.[0-9]+\.[0-9]+)"$', config, re.MULTILINE)
    if not match:
        raise SystemExit("Expected a numeric major.minor.patch in game/project.godot")
    return match[1]


def download(url, output):
    subprocess.run(
        ["curl", "-fsSL", "--retry", "3", "--max-time", "300", "-o", str(output), url],
        check=True,
    )


def unpack(archive, destination, target):
    if target == "macos":
        subprocess.run(["ditto", "-x", "-k", str(archive), str(destination)], check=True)
    else:
        with ZipFile(archive) as package:
            package.extractall(destination)


def install(target):
    version = project_version()
    if os.environ.get("GITHUB_REF_TYPE") == "tag":
        if os.environ["GITHUB_REF_NAME"] != f"v{version}":
            raise SystemExit(f"Release tag must be v{version}, matching game/project.godot")
        notes = Path(".github/RELEASE_NOTES.md").read_text(encoding="utf-8").splitlines()
        if not notes or notes[0] != f"# Tricky {version}" or not any(line.strip() for line in notes[1:]):
            raise SystemExit(f"Release notes must start with '# Tricky {version}' and include a body")
        guide = Path("HOW_TO_PLAY.txt").read_text(encoding="utf-8")
        if not guide.startswith(f"TRICKY v{version} - how to play and run\n"):
            raise SystemExit(f"HOW_TO_PLAY.txt must match v{version}")

    godot = os.environ["GODOT_VERSION"]
    editor = f"Godot_v{godot}-stable"
    suffix, engine_path, template_name, _, _ = TARGETS[target]
    base = f"https://github.com/godotengine/godot/releases/download/{godot}-stable/{editor}"
    runner_temp = Path(os.environ["RUNNER_TEMP"])
    tool_dir = runner_temp / "tricky-godot"
    tool_dir.mkdir(exist_ok=True)
    binary = tool_dir / engine_path.format(editor=editor)
    template_base = {
        "linux": Path(os.environ.get("XDG_DATA_HOME") or Path.home() / ".local/share") / "godot",
        "macos": Path.home() / "Library/Application Support/Godot",
        "windows": Path(os.environ.get("APPDATA") or Path.home() / "AppData/Roaming") / "Godot",
    }[target]
    templates = template_base / "export_templates" / f"{godot}.stable"
    templates.mkdir(parents=True, exist_ok=True)

    with tempfile.TemporaryDirectory(dir=runner_temp) as temp:
        editor_zip = Path(temp) / "editor.zip"
        download(f"{base}_{suffix}", editor_zip)
        unpack(editor_zip, tool_dir, target)
        if target != "windows":
            binary.chmod(0o755)
        subprocess.run([str(binary), "--version"], check=True, timeout=30)

        templates_zip = Path(temp) / "templates.tpz"
        download(f"{base}_export_templates.tpz", templates_zip)
        with ZipFile(templates_zip) as package:
            for filename in (template_name, "version.txt"):
                with package.open(f"templates/{filename}") as source:
                    with (templates / filename).open("wb") as target_file:
                        shutil.copyfileobj(source, target_file)

    with Path(os.environ["GITHUB_ENV"]).open("a", encoding="utf-8") as destination:
        destination.write(f"GODOT={binary}\n")


def smoke(target):
    _, _, _, archive_name, executable = TARGETS[target]
    archive = Path(f"export/Tricky_v{project_version()}_{archive_name}.zip").resolve()
    with ZipFile(archive) as package:
        if broken := package.testzip():
            raise SystemExit(f"Invalid ZIP entry: {broken}")
        entry = package.getinfo(executable)
        guide = "HOW_TO_PLAY.txt" if target == "macos" else "Tricky/HOW_TO_PLAY.txt"
        package.getinfo(guide)
        if Path("game/addons/godotsteam/godotsteam.gdextension").is_file():
            license_file = (
                "GodotSteam-LICENSE.md" if target == "macos" else "Tricky/GodotSteam-LICENSE.md"
            )
            package.getinfo(license_file)
            filenames = {Path(name).name for name in package.namelist()}
            for library in STEAM_LIBRARIES[target]:
                if library not in filenames:
                    raise SystemExit(f"Missing GodotSteam library: {library}")
        if target != "windows" and not entry.external_attr >> 16 & stat.S_IXUSR:
            raise SystemExit(f"Non-executable archive entry: {executable}")

    with tempfile.TemporaryDirectory() as temp:
        folder = Path(temp) / "package"
        folder.mkdir()
        unpack(archive, folder, target)
        binary = folder / executable
        if target == "linux":
            binary.chmod(0o755)
        log = Path(temp) / "startup.log"
        try:
            subprocess.run(
                [str(binary), "--headless", "--quit-after", "120", "--log-file", str(log)],
                cwd=binary.parent, check=True, timeout=60,
            )
        finally:
            output = log.read_text(encoding="utf-8", errors="replace") if log.exists() else ""
            print(output)
        if "Registry:" not in output or re.search(r"^(SCRIPT ERROR|ERROR):", output, re.MULTILINE):
            raise SystemExit("The exported game did not initialize cleanly")
        crash_log_smoke(target, binary, Path(temp))


def user_dir(target):
    """Godot's user:// for Tricky (config/custom_user_dir_name) on each OS."""
    if target == "windows":
        return Path(os.environ["APPDATA"]) / "Tricky"
    if target == "macos":
        return Path.home() / "Library" / "Application Support" / "Tricky"
    return Path(os.environ.get("XDG_DATA_HOME") or Path.home() / ".local" / "share") / "Tricky"


def crash_log_smoke(target, binary, temp):
    """Issue #27: a stale session marker becomes a crash report and a clean quit leaves no marker."""
    data = user_dir(target)
    sessions = data / "sessions"
    reports = data / "crash_reports"
    sessions.mkdir(parents=True, exist_ok=True)
    before = set(reports.glob("crash_*.log")) if reports.is_dir() else set()
    (sessions / "0.txt").write_text("CI fake crashed session\n", encoding="utf-8")
    log = temp / "crashlog.log"
    try:
        subprocess.run(
            [str(binary), "--headless", "--quit-after", "120", "--log-file", str(log), "--", "crashlog=1"],
            cwd=binary.parent, check=True, timeout=60,
        )
    finally:
        output = log.read_text(encoding="utf-8", errors="replace") if log.exists() else ""
        print(output)
    new_reports = set(reports.glob("crash_*.log")) - before if reports.is_dir() else set()
    if "previous session did not quit normally" not in output or not new_reports:
        raise SystemExit(f"Crash log: the stale marker did not become a crash report in {reports}")
    if "CI fake crashed session" not in next(iter(new_reports)).read_text(encoding="utf-8", errors="replace"):
        raise SystemExit("Crash log: the crash report does not contain the crashed session's marker")
    if "session ended normally" not in output or list(sessions.glob("*.txt")):
        raise SystemExit(f"Crash log: a clean quit left a session marker in {sessions}")
    print(f"Crash log OK on {target}: report {next(iter(new_reports)).name} in {reports}")


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("command", choices=["setup", "smoke"])
    parser.add_argument("target", choices=TARGETS)
    args = parser.parse_args()
    {"setup": install, "smoke": smoke}[args.command](args.target)
