"""Prepare versioned release files from the latest release tag."""
import argparse
from pathlib import Path
import re
import subprocess

from desktop_ci import project_version


VERSION = r"(?:0|[1-9][0-9]*)\.(?:0|[1-9][0-9]*)\.(?:0|[1-9][0-9]*)"


def git(*args):
    return subprocess.check_output(["git", *args], text=True, encoding="utf-8").strip()


def release_base():
    for tag in git("tag", "--merged", "HEAD", "--sort=-version:refname").splitlines():
        if re.fullmatch(f"v{VERSION}", tag):
            return tag
    raise SystemExit("No reachable release tag (vMAJOR.MINOR.PATCH). Fetch tags and try again.")


def infer_bump(commits):
    if re.search(r"(?m)^(?:[\w-]+(?:\([^\n)]*\))?!:|BREAKING[ -]CHANGE:)", commits):
        return "major"
    if re.search(r"(?m)^feat(?:\([^\n)]*\))?:", commits):
        return "minor"
    return "patch"


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--bump", choices=("auto", "major", "minor", "patch"), default="auto")
    parser.add_argument("--notes-file", type=Path, help="Player-facing Markdown body")
    parser.add_argument("--dry-run", action="store_true")
    args = parser.parse_args()

    base = release_base()
    revision_range = f"{base}..HEAD"
    commits = git("log", "--no-merges", "--format=%B", revision_range)
    if args.bump == "auto" and not commits:
        parser.error("No commits since the last release. Use an explicit bump for pending changes.")
    bump = infer_bump(commits) if args.bump == "auto" else args.bump
    major, minor, patch = (int(part) for part in base[1:].split("."))
    versions = {"major": (major + 1, 0, 0), "minor": (major, minor + 1, 0), "patch": (major, minor, patch + 1)}
    version = ".".join(map(str, versions[bump]))
    current = project_version()
    if current not in (base[1:], version):
        parser.error(f"Project version {current} differs from both {base[1:]} and the proposed {version}.")
    if f"v{version}" in git("tag", "--list").splitlines():
        parser.error(f"Tag v{version} already exists.")

    if args.notes_file:
        body = args.notes_file.read_text(encoding="utf-8").strip()
    else:
        subjects = git("log", "--no-merges", "--format=%s", revision_range).splitlines()
        body = "\n".join(f"- {subject}" for subject in subjects)
    if not body:
        parser.error("Provide release notes with --notes-file.")

    project = Path("game/project.godot")
    guide = Path("HOW_TO_PLAY.txt")
    notes = Path(".github/RELEASE_NOTES.md")
    guide_text, replacements = re.subn(
        rf"(?m)^TRICKY v{VERSION}(?= - how to play and run$)",
        f"TRICKY v{version}", guide.read_text(encoding="utf-8"),
    )
    if replacements != 1:
        parser.error("Expected one version header in HOW_TO_PLAY.txt.")
    updates = {
        project: project.read_text(encoding="utf-8").replace(
            f'\nconfig/version="{current}"\n', f'\nconfig/version="{version}"\n', 1
        ),
        guide: guide_text,
        notes: f"# Tricky {version}\n\n{body}\n",
    }

    print(f"{base} -> v{version} ({bump})")
    if args.dry_run:
        print(updates[notes])
        return
    for path, content in updates.items():
        path.write_text(content, encoding="utf-8", newline="\n")
        print(f"Updated {path}")


if __name__ == "__main__":
    main()
