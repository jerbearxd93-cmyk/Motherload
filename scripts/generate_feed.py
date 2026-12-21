#!/usr/bin/env python3
"""Generate a Feather / AltStore repository feed for the Motherload IPA.

The feed follows the AltStore v2 source schema, which Feather reads without
modification: a top-level `name` / `identifier` / `sourceURL`, an `apps` array,
and inside each app the fields Feather needs to show the app and install it
(`downloadURL`, `size`, `version`, `versionDate`, `minOSVersion`, `iconURL`,
plus a `versions` history with `version`, `date`, `downloadURL` and `size`).

Everything here uses the standard library only: the app icon is drawn into a
120x120 PNG with `zlib` and `struct`, so the workflow needs no image tooling.

Usage:
    generate_feed.py --ipa Motherload.ipa \
        --release-repo OWNER/feed-repo --tag latest \
        --icon-output icon.png --previous feather-repo.json
"""

from __future__ import annotations

import argparse
import json
import os
import struct
import sys
import zlib
from datetime import datetime, timezone

APP_NAME = "Motherload"
BUNDLE_ID = "com.example.motherload"
DEVELOPER = "Motherload"
MIN_OS = "16.0"
SOURCE_NAME = "Motherload"
SOURCE_IDENTIFIER = "com.example.motherload.source"
TINT_COLOR = "#FF8C1A"
ICON_FILE = "icon.png"
ICON_SCALE = 5

SUBTITLE = "Dig for ore on Mars"

DESCRIPTION = (
    "A portrait mining game set under the surface of Mars. Fly your pod "
    "through a tile-based mine stretching 10,000 feet down, drill sideways and "
    "down, haul ore, artifacts and buried treasure up to the Mineral "
    "Processor, and spend the profits on drill, hull, engine, fuel tank, "
    "radiator and cargo bay upgrades. Gas pockets, lava, hard landings and an "
    "empty tank all cost hull, and Mr. Natas keeps talking the deeper you go. "
    "His guardian is waiting at the bottom of the mine."
)

VERSION_DESCRIPTION = (
    "Unsigned build from GitHub Actions (macos-15, XcodeGen, iOS 16.0+). "
    "Feather or AltStore signs it with your own certificate when installing."
)


# ---------------------------------------------------------------------------
# App icon: a 24x24 pixel scene scaled up to 120x120, written as a PNG.
# ---------------------------------------------------------------------------

SKY_TOP = (26, 18, 38, 255)
SKY_BOTTOM = (62, 28, 46, 255)
STAR = (226, 214, 240, 255)
GROUND = (158, 86, 55, 255)
GROUND_DARK = (120, 62, 40, 255)
GROUND_LIGHT = (188, 118, 74, 255)
GOLD = (214, 162, 58, 255)
GOLD_DARK = (150, 104, 28, 255)
GLASS = (96, 186, 224, 255)
GLASS_LIGHT = (186, 228, 246, 255)
METAL = (196, 200, 212, 255)
FLAME = (255, 150, 60, 255)


def _blend(a, b, t):
    return tuple(int(round(a[i] + (b[i] - a[i]) * t)) for i in range(4))


def _icon_grid():
    n = 24
    grid = [[(0, 0, 0, 0) for _ in range(n)] for _ in range(n)]

    def put(x, y, color):
        if 0 <= x < n and 0 <= y < n:
            grid[y][x] = color

    def rect(x0, y0, x1, y1, color):
        for y in range(y0, y1 + 1):
            for x in range(x0, x1 + 1):
                put(x, y, color)

    # Night sky over the Martian horizon.
    for y in range(0, 16):
        row = _blend(SKY_TOP, SKY_BOTTOM, y / 15.0)
        for x in range(n):
            put(x, y, row)
    for (x, y) in [(3, 2), (7, 1), (18, 2), (21, 4), (11, 3), (15, 1)]:
        put(x, y, STAR)

    # Ground.
    rect(0, 17, n - 1, n - 1, GROUND)
    rect(0, 17, n - 1, 17, GROUND_LIGHT)
    for x in range(0, n, 3):
        put(x, 19, GROUND_DARK)
        put(x + 1, 21, GROUND_DARK)
    rect(0, n - 2, n - 1, n - 1, GROUND_DARK)

    # The mining pod: hull, cockpit, drill, thruster.
    rect(6, 8, 17, 14, GOLD)
    rect(5, 10, 18, 13, GOLD)
    rect(6, 15, 17, 15, GOLD_DARK)
    rect(9, 9, 14, 12, GLASS)
    rect(10, 10, 11, 10, GLASS_LIGHT)
    rect(11, 16, 12, 17, METAL)
    rect(10, 18, 13, 18, METAL)
    rect(7, 6, 8, 8, METAL)
    rect(15, 6, 16, 8, METAL)
    rect(7, 5, 8, 5, FLAME)
    rect(15, 5, 16, 5, FLAME)
    put(5, 11, FLAME)
    put(18, 11, FLAME)

    return grid


def write_icon(path, scale=ICON_SCALE):
    """Write an RGBA PNG with no third-party dependencies."""
    grid = _icon_grid()
    n = len(grid)
    size = n * scale

    raw = bytearray()
    for y in range(size):
        raw.append(0)  # filter type: none
        row = grid[y // scale]
        for x in range(size):
            raw.extend(row[x // scale])

    def chunk(tag, payload):
        return (struct.pack(">I", len(payload)) + tag + payload
                + struct.pack(">I", zlib.crc32(tag + payload) & 0xFFFFFFFF))

    ihdr = struct.pack(">IIBBBBB", size, size, 8, 6, 0, 0, 0)
    with open(path, "wb") as handle:
        handle.write(b"\x89PNG\r\n\x1a\n")
        handle.write(chunk(b"IHDR", ihdr))
        handle.write(chunk(b"IDAT", zlib.compress(bytes(raw), 9)))
        handle.write(chunk(b"IEND", b""))
    return size


# ---------------------------------------------------------------------------
# Feed
# ---------------------------------------------------------------------------

def parse_args(argv):
    parser = argparse.ArgumentParser(description="Generate a Feather/AltStore feed.")
    parser.add_argument("--ipa", required=True, help="path to the built .ipa")
    parser.add_argument("--output", default="feather-repo.json", help="feed file to write")
    parser.add_argument("--download-url", help="direct URL of the .ipa")
    parser.add_argument("--release-repo", help="public owner/repo hosting the release")
    parser.add_argument("--repo", help="alias for --release-repo")
    parser.add_argument("--tag", help="release tag, used to derive the download URL")
    parser.add_argument("--feed-branch", default="main", help="branch the feed is published on")
    parser.add_argument("--source-url", help="public URL of this feed file itself")
    parser.add_argument("--version", default="1.0", help="CFBundleShortVersionString")
    parser.add_argument("--version-date", help="ISO 8601 date, defaults to now")
    parser.add_argument("--previous", help="existing feed to merge version history from")
    parser.add_argument("--icon-url", help="app icon URL shown in Feather")
    parser.add_argument("--icon-output", help="also write the generated app icon PNG here")
    return parser.parse_args(argv)


def _raw_url(repo, branch, name):
    return "https://raw.githubusercontent.com/{0}/{1}/{2}".format(repo, branch, name)


def resolve_download_url(args):
    if args.download_url:
        return args.download_url
    repo = args.release_repo or args.repo
    if repo and args.tag:
        return "https://github.com/{0}/releases/download/{1}/Motherload.ipa".format(
            repo, args.tag)
    raise SystemExit(
        "Pass --download-url, or --release-repo and --tag so the URL can be derived.")


def resolve_source_url(args):
    if args.source_url:
        return args.source_url
    repo = args.release_repo or args.repo
    if not repo:
        return None
    return _raw_url(repo, args.feed_branch, os.path.basename(args.output))


def resolve_icon_url(args):
    if args.icon_url:
        return args.icon_url
    repo = args.release_repo or args.repo
    if not repo:
        return None
    return _raw_url(repo, args.feed_branch, ICON_FILE)


def load_previous(path):
    if not path or not os.path.exists(path):
        return None
    try:
        with open(path, "r", encoding="utf-8") as handle:
            data = json.load(handle)
    except (OSError, ValueError) as error:
        print("Skipping unreadable previous feed ({0}): {1}".format(path, error),
              file=sys.stderr)
        return None
    if not isinstance(data, dict) or not isinstance(data.get("apps"), list):
        return None
    return data


def normalise_version(entry):
    """AltStore v2 wants `date`; older feeds only carried `versionDate`."""
    if not isinstance(entry, dict):
        return None
    stamp = entry.get("date") or entry.get("versionDate") or ""
    if stamp:
        entry["date"] = stamp
        entry["versionDate"] = stamp
    return entry


def previous_versions(previous):
    """Every version already listed for this bundle, newest first."""
    if not previous:
        return []
    for app in previous.get("apps", []):
        if app.get("bundleIdentifier") != BUNDLE_ID:
            continue
        versions = app.get("versions")
        if isinstance(versions, list) and versions:
            return [normalise_version(v) for v in versions if isinstance(v, dict)]
        # A single-version feed: promote its top-level fields to a version entry.
        if app.get("downloadURL"):
            return [normalise_version({
                "version": app.get("version", "0"),
                "versionDate": app.get("versionDate", ""),
                "versionDescription": app.get("versionDescription", ""),
                "downloadURL": app["downloadURL"],
                "size": app.get("size", 0),
                "minOSVersion": app.get("minOSVersion", MIN_OS),
            })]
    return []


def main(argv):
    args = parse_args(argv)

    if not os.path.isfile(args.ipa):
        raise SystemExit("IPA not found: {0}".format(args.ipa))
    size = os.path.getsize(args.ipa)
    download_url = resolve_download_url(args)
    version_date = args.version_date or datetime.now(timezone.utc).strftime("%Y-%m-%dT%H:%M:%SZ")

    if args.icon_output:
        pixels = write_icon(args.icon_output)
        print("Wrote {0} ({1}x{1})".format(args.icon_output, pixels))

    entry = normalise_version({
        "version": args.version,
        "versionDate": version_date,
        "versionDescription": VERSION_DESCRIPTION,
        "downloadURL": download_url,
        "size": size,
        "minOSVersion": MIN_OS,
    })

    versions = [entry]
    for old in previous_versions(load_previous(args.previous)):
        same_version = old.get("version") == entry["version"]
        same_build = old.get("downloadURL") == entry["downloadURL"]
        if not same_version and not same_build:
            versions.append(old)

    app = {
        "name": APP_NAME,
        "bundleIdentifier": BUNDLE_ID,
        "developerName": DEVELOPER,
        "subtitle": SUBTITLE,
        "localizedDescription": DESCRIPTION,
        "version": entry["version"],
        "versionDate": entry["versionDate"],
        "date": entry["date"],
        "versionDescription": VERSION_DESCRIPTION,
        "downloadURL": download_url,
        "size": size,
        "minOSVersion": MIN_OS,
        "tintColor": TINT_COLOR,
        "category": "games",
        "versions": versions,
    }
    icon_url = resolve_icon_url(args)
    if icon_url:
        app["iconURL"] = icon_url

    feed = {
        "name": SOURCE_NAME,
        "identifier": SOURCE_IDENTIFIER,
        "subtitle": "A Mars mining pod and a very deep mine",
        "apps": [app],
    }
    source_url = resolve_source_url(args)
    if source_url:
        feed["sourceURL"] = source_url

    with open(args.output, "w", encoding="utf-8") as handle:
        json.dump(feed, handle, indent=2, ensure_ascii=False)
        handle.write("\n")

    print("Wrote {0}: {1} {2}, {3} bytes, {4} version(s) listed".format(
        args.output, APP_NAME, args.version, size, len(versions)))
    print("downloadURL: {0}".format(download_url))
    if source_url:
        print("sourceURL: {0}".format(source_url))
    if icon_url:
        print("iconURL: {0}".format(icon_url))
    return 0


if __name__ == "__main__":
    sys.exit(main(sys.argv[1:]))
