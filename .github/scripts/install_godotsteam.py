"""Install the pinned GodotSteam desktop GDExtension into the Tricky project."""
import argparse
import hashlib
from pathlib import Path
import tempfile
from zipfile import ZipFile

from desktop_ci import download


VERSION = "4.24"
URL = "https://store.godotengine.org/asset/godotsteam/godotsteam-gdextension/download/8276/"
SHA256 = "d4358888959a03f4df0c71aafbcdca8f34b8cb9d4522aa5c8454f0e9e3debbf7"
ADDON = "addons/godotsteam"
GAME = Path(__file__).resolve().parents[2] / "game"


def install(archive):
    with archive.open("rb") as source:
        digest = hashlib.file_digest(source, "sha256").hexdigest()
    if digest != SHA256:
        raise SystemExit(f"GodotSteam {VERSION} archive SHA-256 mismatch: {digest}")

    with ZipFile(archive) as package:
        # Keep the native extension and license. The separate editor updater is unnecessary.
        for entry in package.namelist():
            path = Path(entry)
            if entry.startswith(f"{ADDON}/") and path.suffix in {".gdextension", ".dll", ".so", ".dylib"}:
                package.extract(entry, GAME)
        package.extract(f"{ADDON}/license.md", GAME)
    print(f"Installed GodotSteam {VERSION} in {GAME / ADDON}")


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--archive", type=Path, help="use a previously downloaded official ZIP")
    args = parser.parse_args()
    if args.archive:
        install(args.archive)
    else:
        with tempfile.TemporaryDirectory() as temp:
            archive = Path(temp) / "godotsteam.zip"
            download(URL, archive)
            install(archive)
