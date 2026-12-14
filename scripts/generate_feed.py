#!/usr/bin/env python3
"""Generate a Feather / AltStore repository feed for the Motherload IPA.

The feed follows the standard AltStore source schema, which Feather reads
without modification: a top-level `name` / `identifier`, an `apps` array, and
inside each app the fields Feather needs to show the app and install it
(`downloadURL`, `size`, `version`, `versionDate`, `minOSVersion`, ...).

The app also carries a `versions` array so upgrading to a new tag keeps the
older builds listed in Feather's version picker. An existing feed passed with
`--previous` is merged into that history.

Usage:
    generate_feed.py --ipa Motherload.ipa \
        --download-url https://github.com/OWNER/REPO/releases/download/v1.0.0/Motherload.ipa \
        --version 1.0.0 --previous feather-repo.json
"""

from __future__ import annotations

import argparse
import json
import os
import sys
from datetime import datetime, timezone

APP_NAME = "Motherload"
BUNDLE_ID = "com.example.motherload"
DEVELOPER = "Motherload"
MIN_OS = "16.0"
SOURCE_NAME = "Motherload"
SOURCE_IDENTIFIER = "com.example.motherload.source"
TINT_COLOR = "#FF8C1A"

SUBTITLE = "Dig for ore on Mars"

DESCRIPTION = (
    "A portrait mining game set under the surface of Mars. Fly your pod "
    "through a tile-based mine stretching from the surface to 7,000 feet, "
    "drill sideways and down, haul ore and artifacts up to the Mineral "
    "Processor, and spend the profits on drill, hull, engine, fuel tank, "
    "radiator and cargo bay upgrades. Gas pockets, lava and fall damage all "
    "cost hull, and Mr. Natas keeps talking the deeper you go. His guardian "
    "is waiting at the bottom of the mine."
)

VERSION_DESCRIPTION = (
    "Unsigned build from GitHub Actions (macos-latest, XcodeGen, iOS 16.0+). "
    "Sign it with Feather or AltStore before installing."
)


def parse_args(argv):
    parser = argparse.ArgumentParser(description="Generate a Feather/AltStore feed.")
    parser.add_argument("--ipa", required=True, help="path to the built .ipa")
    parser.add_argument("--output", default="feather-repo.json", help="feed file to write")
    parser.add_argument("--download-url", help="direct URL of the .ipa")
    parser.add_argument("--release-repo", help="public owner/repo that hosts the release, used to derive the download URL")
    parser.add_argument("--repo", help="alias for --release-repo")
    parser.add_argument("--tag", help="release tag, used to derive the download URL")
    parser.add_argument("--version", default="1.0", help="CFBundleShortVersionString")
    parser.add_argument("--version-date", help="ISO 8601 date, defaults to now")
    parser.add_argument("--previous", help="existing feed to merge version history from")
    parser.add_argument("--icon-url", help="optional app icon URL shown in Feather")
    return parser.parse_args(argv)


def resolve_download_url(args):
    if args.download_url:
        return args.download_url
    repo = args.release_repo or args.repo
    if repo and args.tag:
        return "https://github.com/{0}/releases/download/{1}/Motherload.ipa".format(
            repo, args.tag)
    raise SystemExit(
        "Pass --download-url, or --release-repo and --tag so the URL can be derived.")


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


def previous_versions(previous):
    """Every version already listed for this bundle, newest first."""
    if not previous:
        return []
    for app in previous.get("apps", []):
        if app.get("bundleIdentifier") != BUNDLE_ID:
            continue
        versions = app.get("versions")
        if isinstance(versions, list) and versions:
            return [v for v in versions if isinstance(v, dict)]
        # A single-version feed: promote its top-level fields to a version entry.
        if app.get("downloadURL"):
            return [{
                "version": app.get("version", "0"),
                "versionDate": app.get("versionDate", ""),
                "versionDescription": app.get("versionDescription", ""),
                "downloadURL": app["downloadURL"],
                "size": app.get("size", 0),
                "minOSVersion": app.get("minOSVersion", MIN_OS),
            }]
    return []


def main(argv):
    args = parse_args(argv)

    if not os.path.isfile(args.ipa):
        raise SystemExit("IPA not found: {0}".format(args.ipa))
    size = os.path.getsize(args.ipa)
    download_url = resolve_download_url(args)
    version_date = args.version_date or datetime.now(timezone.utc).strftime("%Y-%m-%dT%H:%M:%SZ")

    entry = {
        "version": args.version,
        "versionDate": version_date,
        "versionDescription": VERSION_DESCRIPTION,
        "downloadURL": download_url,
        "size": size,
        "minOSVersion": MIN_OS,
    }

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
        "versionDescription": VERSION_DESCRIPTION,
        "downloadURL": download_url,
        "size": size,
        "minOSVersion": MIN_OS,
        "tintColor": TINT_COLOR,
        "category": "games",
        "versions": versions,
    }
    if args.icon_url:
        app["iconURL"] = args.icon_url

    feed = {
        "name": SOURCE_NAME,
        "identifier": SOURCE_IDENTIFIER,
        "subtitle": "A Mars mining pod and a very deep mine",
        "apps": [app],
    }

    with open(args.output, "w", encoding="utf-8") as handle:
        json.dump(feed, handle, indent=2, ensure_ascii=False)
        handle.write("\n")

    print("Wrote {0}: {1} {2}, {3} bytes, {4} version(s) listed".format(
        args.output, APP_NAME, args.version, size, len(versions)))
    print("downloadURL: {0}".format(download_url))
    return 0


if __name__ == "__main__":
    sys.exit(main(sys.argv[1:]))
