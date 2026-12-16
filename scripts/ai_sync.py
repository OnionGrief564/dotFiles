#!/usr/bin/env python3
"""Merge AI harness manifests into local config files.

Commands:
  json       Merge a JSON manifest into a JSON config file.
  tomlblock  Replace or append a marked TOML block in a config file.

Secrets and machine-specific config stay in the local target files.
"""

import argparse
import json
import os
import shutil
import sys
from datetime import datetime


def merge(base, overlay):
    if isinstance(base, dict) and isinstance(overlay, dict):
        result = dict(base)
        for key, value in overlay.items():
            if key in result:
                result[key] = merge(result[key], value)
            else:
                result[key] = value
        return result
    if isinstance(base, list) and isinstance(overlay, list):
        result = list(base)
        seen = {json.dumps(item, sort_keys=True) for item in result}
        for item in overlay:
            marker = json.dumps(item, sort_keys=True)
            if marker not in seen:
                result.append(item)
                seen.add(marker)
        return result
    return overlay


def backup(path):
    stamp = datetime.now().strftime("%Y%m%d%H%M%S")
    candidate = "{}.bak.{}".format(path, stamp)
    index = 1
    while os.path.exists(candidate):
        candidate = "{}.bak.{}.{}".format(path, stamp, index)
        index += 1
    shutil.copy2(path, candidate)
    return candidate


def cmd_json(args):
    with open(args.manifest, "r", encoding="utf-8") as handle:
        manifest = json.load(handle)
    if not isinstance(manifest, dict):
        sys.exit("Manifest must be a JSON object: {}".format(args.manifest))
    if not manifest:
        print("  skip: {} has no entries".format(args.manifest))
        return

    target_exists = os.path.exists(args.target)
    target = {}
    if target_exists:
        with open(args.target, "r", encoding="utf-8") as handle:
            target = json.load(handle)
        if not isinstance(target, dict):
            sys.exit("Target must be a JSON object: {}".format(args.target))

    overlay = {args.key: manifest} if args.key else manifest
    merged = merge(target, overlay)

    if target_exists and merged == target:
        print("  ok: {}".format(args.target))
        return

    if args.dry_run:
        print("[dry-run] merge: {} -> {}".format(args.manifest, args.target))
        return

    parent = os.path.dirname(os.path.abspath(args.target))
    os.makedirs(parent, exist_ok=True)
    if target_exists:
        backup(args.target)
    with open(args.target, "w", encoding="utf-8", newline="\n") as handle:
        json.dump(merged, handle, indent=2, ensure_ascii=False)
        handle.write("\n")
    print("  merge: {} -> {}".format(args.manifest, args.target))


def cmd_toml(args):
    with open(args.manifest, "r", encoding="utf-8") as handle:
        content = handle.read()
    active = [
        line
        for line in content.splitlines()
        if line.strip() and not line.lstrip().startswith("#")
    ]
    if not active:
        print("  skip: {} has no active entries".format(args.manifest))
        return

    start_marker = "# >>> dotfiles ai:{} >>>".format(args.name)
    end_marker = "# <<< dotfiles ai:{} <<<".format(args.name)

    target_exists = os.path.exists(args.target)
    existing = ""
    eol = "\n"
    if target_exists:
        with open(args.target, "r", encoding="utf-8", newline="") as handle:
            existing = handle.read()
        if "\r\n" in existing:
            eol = "\r\n"

    body = content.strip("\n").replace("\r\n", "\n").split("\n")
    block = eol.join([start_marker] + body + [end_marker])

    start_index = existing.find(start_marker)
    end_index = existing.find(end_marker)
    if start_index != -1 and end_index != -1 and end_index > start_index:
        new_text = (
            existing[:start_index]
            + block
            + existing[end_index + len(end_marker) :]
        )
    elif existing:
        if existing.endswith("\n"):
            new_text = existing + eol + block + eol
        else:
            new_text = existing + eol + eol + block + eol
    else:
        new_text = block + eol

    if target_exists and new_text == existing:
        print("  ok: {}".format(args.target))
        return

    if args.dry_run:
        print(
            "[dry-run] update managed block '{}' in {}".format(
                args.name, args.target
            )
        )
        return

    parent = os.path.dirname(os.path.abspath(args.target))
    os.makedirs(parent, exist_ok=True)
    if target_exists:
        backup(args.target)
    with open(args.target, "w", encoding="utf-8", newline="") as handle:
        handle.write(new_text)
    print("  merge: {} -> {}".format(args.manifest, args.target))


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    subparsers = parser.add_subparsers(dest="command", required=True)

    json_parser = subparsers.add_parser("json")
    json_parser.add_argument("--manifest", required=True)
    json_parser.add_argument("--target", required=True)
    json_parser.add_argument("--key", default="")
    json_parser.add_argument("--dry-run", action="store_true")
    json_parser.set_defaults(func=cmd_json)

    toml_parser = subparsers.add_parser("tomlblock")
    toml_parser.add_argument("--manifest", required=True)
    toml_parser.add_argument("--target", required=True)
    toml_parser.add_argument("--name", required=True)
    toml_parser.add_argument("--dry-run", action="store_true")
    toml_parser.set_defaults(func=cmd_toml)

    args = parser.parse_args()
    args.func(args)


if __name__ == "__main__":
    main()
