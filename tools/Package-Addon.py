#!/usr/bin/env python3
# Adventurer Companion
# Copyright (c) 2026 HappyWinMore
# All rights reserved.
"""Package runtime files; verify manifest and nested XML dependencies."""
import argparse
from pathlib import Path, PurePosixPath
import re
import xml.etree.ElementTree as ET
import zipfile

ROOT = Path(__file__).resolve().parent.parent
ADDON = "AdventurerCompanion"


def manifest(root):
    toc = root / f"{ADDON}.toc"
    version = None
    paths = []
    for raw in toc.read_text(encoding="utf-8-sig").splitlines():
        line = raw.strip()
        if line.startswith("## Version:"):
            version = line.split(":", 1)[1].strip()
        elif line and not line.startswith("#"):
            paths.append(line.replace("\\", "/"))
    if not version or not re.fullmatch(r"[0-9]+\.[0-9]+\.[0-9]+(?:[-.][A-Za-z0-9.-]+)?", version):
        raise ValueError(f"Missing or invalid TOC version: {version}")
    if not paths:
        raise ValueError("TOC contains no runtime files")
    return version, paths


def runtime_files(root):
    version, paths = manifest(root)
    files = set()

    def add(rel):
        path = PurePosixPath(rel.replace("\\", "/"))
        if path.is_absolute() or ".." in path.parts or ":" in str(path):
            raise ValueError(f"Unsafe package path: {rel}")
        source = root / path
        # Check actual spelling even on a case-insensitive development machine.
        current = root
        for part in path.parts:
            if part not in {child.name for child in current.iterdir()}:
                raise FileNotFoundError(f"Missing or wrong-case runtime file: {path}")
            current = current / part
        if not source.is_file() or not source.resolve().is_relative_to(root.resolve()):
            raise ValueError(f"Not a project file: {path}")
        if path in files:
            return
        files.add(path)
        if path.suffix.lower() == ".xml":
            for element in ET.parse(source).iter():
                tag = element.tag.rsplit("}", 1)[-1]
                reference = element.get("file")
                if tag in ("Script", "Include") and reference:
                    add(str(path.parent / reference.replace("\\", "/")))

    for rel in [
        f"{ADDON}.toc", "Bindings.xml", "LICENSE.txt", "LICENSE-WoWSims.txt",
        "THIRD-PARTY-LICENSES.md", "assets/minimap-icon.tga", *paths,
    ]:
        add(rel)
    # Preserve the full bundled third-party library, including its notices.
    for path in sorted((root / "libs" / "LibDBIcon-1.0").rglob("*")):
        if path.is_file():
            add(path.relative_to(root).as_posix())
    return version, files


def build(root, destination, expected_version=None):
    version, files = runtime_files(root)
    if expected_version and version != expected_version:
        raise ValueError(f"TOC version {version} does not match {expected_version}")
    destination.mkdir(parents=True, exist_ok=True)
    output = destination / f"{ADDON}-{version}-forever.zip"
    expected = {f"{ADDON}/{path.as_posix()}" for path in files}
    with zipfile.ZipFile(output, "w", compression=zipfile.ZIP_DEFLATED) as archive:
        for path in sorted(files):
            archive.write(root / path, f"{ADDON}/{path.as_posix()}")
    with zipfile.ZipFile(output) as archive:
        if archive.testzip() is not None or set(archive.namelist()) != expected:
            raise ValueError("Release archive failed verification")
        for path in files:
            if archive.read(f"{ADDON}/{path.as_posix()}") != (root / path).read_bytes():
                raise ValueError(f"Archive content mismatch: {path}")
    print(f"Verified {len(files)} runtime files: {output}")
    return output


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--version", help="Expected release version (without v)")
    parser.add_argument("--output", type=Path, default=ROOT / "dist")
    args = parser.parse_args()
    build(ROOT, args.output, args.version)
