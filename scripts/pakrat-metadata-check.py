#!/usr/bin/env python3
"""Validate app-owned Pak Rat and reproducible-release metadata."""

from __future__ import annotations

import argparse
import json
import pathlib
import re


SHA_IMAGE = re.compile(r"^[a-z0-9./_-]+(?:\.[a-z0-9./_-]+)*@sha256:[a-f0-9]{64}$")


parser = argparse.ArgumentParser(description=__doc__)
parser.add_argument(
    "--root",
    type=pathlib.Path,
    default=pathlib.Path(__file__).resolve().parent.parent,
    help="directory holding pakrat.json, pak.json and release-lock.json",
)
ROOT = parser.parse_args().root


def load(name: str) -> dict:
    path = ROOT / name
    try:
        value = json.loads(path.read_text(encoding="utf-8"))
    except (OSError, json.JSONDecodeError) as exc:
        raise SystemExit(f"{name}: {exc}") from exc
    if not isinstance(value, dict):
        raise SystemExit(f"{name}: root must be an object")
    return value


def require(condition: bool, message: str) -> None:
    if not condition:
        raise SystemExit(f"pakrat-metadata-check: {message}")


metadata = load("pakrat.json")
runtime = load("pak.json")
release_lock = load("release-lock.json")

require(metadata.get("schema") == 1, "pakrat.json schema must be 1")
require(metadata.get("id") == "org.umrk.itchio", "unexpected app id")
require(metadata.get("name") == "Itch.io", "unexpected app name")
require(metadata.get("repo_url") == "https://github.com/Utility-Muffin-Research-Kitchen/Leaf-Itchio-Pak", "unexpected repo URL")
require("compat" not in metadata, "NextUI compatibility metadata is not allowed")
author = metadata.get("author")
require(isinstance(author, str) and author != "", "pakrat.json author is required")
require(
    author == runtime.get("author"),
    f"pakrat.json author {author!r} must match pak.json author {runtime.get('author')!r}",
)

EXPECTED_PACKAGES = (
    ("mlp1", "Itch-io.mlp1.pak.zip"),
    ("mlp1-xylem", "Itch-io.mlp1-xylem.pak.zip"),
    ("rgdsplus-xylem", "Itch-io.rgdsplus-xylem.pak.zip"),
)

packages = metadata.get("leaf", {}).get("packages", [])
require(
    isinstance(packages, list) and len(packages) == len(EXPECTED_PACKAGES),
    f"expected {len(EXPECTED_PACKAGES)} Leaf packages",
)
version = runtime.get("pak_version")
require(isinstance(version, str) and re.fullmatch(r"\d+\.\d+\.\d+", version) is not None,
        "pak.json pak_version must be X.Y.Z")
for package, (platform, artifact_name) in zip(packages, EXPECTED_PACKAGES):
    require(package.get("platform") == platform, f"package platform must be {platform}")
    require(package.get("version") == version, f"{platform}: Pak Rat and runtime versions must agree")
    require(package.get("artifact_name") == artifact_name, f"{platform}: unexpected artifact name")
    require(package.get("install_name") == "Itch-io.pak", f"{platform}: unexpected install name")
    require(package.get("runtime_manifest_path") == "pak.json", f"{platform}: unexpected runtime manifest path")
    require(package.get("package_dir") == f"build/{platform}/package/Itch-io.pak",
            f"{platform}: unexpected package directory")
    require(
        package.get("build_command") == ["make", "package-platform", f"PLATFORM={platform}"],
        f"{platform}: unexpected package build command",
    )

# The build scripts stamp their default APP_VERSION into the binary and the
# packaged pak.json, and the release workflow publishes the notes for the tag.
for name, pattern in (
    ("Makefile", r"^APP_VERSION \?= (\S+)$"),
    ("scripts/build.sh", r"^APP_VERSION=\$\{APP_VERSION:-([^}]+)\}$"),
    ("scripts/package.sh", r"^APP_VERSION=\$\{APP_VERSION:-([^}]+)\}$"),
):
    match = re.search(pattern, (ROOT / name).read_text(encoding="utf-8"), re.MULTILINE)
    require(match is not None and match.group(1) == version,
            f"{name} default APP_VERSION must be {version}")
require((ROOT / "docs" / f"release-notes-v{version}.md").is_file(),
        f"docs/release-notes-v{version}.md is required")

require(release_lock.get("schema") == 1, "release-lock.json schema must be 1")
for key in ("catastrophe_commit", "xylem_catastrophe_commit"):
    commit = release_lock.get(key, "")
    require(
        isinstance(commit, str) and re.fullmatch(r"[a-f0-9]{40}", commit) is not None,
        f"{key} must be a full Git SHA",
    )
for key in ("mlp1_toolchain_image", "xylem_toolchain_image", "go_image"):
    image = release_lock.get(key, "")
    require(isinstance(image, str) and SHA_IMAGE.fullmatch(image) is not None, f"{key} must be digest-pinned")

makefile_text = (ROOT / "Makefile").read_text(encoding="utf-8")
for var, lock_key in (
    ("XYLEM_IMAGE", "xylem_toolchain_image"),
    ("XYLEM_CATASTROPHE_REF", "xylem_catastrophe_commit"),
):
    match = re.search(rf"^{var} [?:]= (\S+)$", makefile_text, re.MULTILINE)
    require(match is not None and match.group(1) == release_lock[lock_key],
            f"Makefile {var} must match release-lock.json {lock_key}")
build_sh_text = (ROOT / "scripts/build.sh").read_text(encoding="utf-8")
build_match = re.search(r"^XYLEM_IMAGE=\$\{XYLEM_IMAGE:-([^}]+)\}$", build_sh_text, re.MULTILINE)
require(build_match is not None and build_match.group(1) == release_lock["xylem_toolchain_image"],
        "scripts/build.sh default XYLEM_IMAGE must match release-lock.json xylem_toolchain_image")

print("pakrat-metadata-check: PASS")
