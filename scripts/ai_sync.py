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


def assert_safe_target(path, root):
    abs_path = os.path.abspath(path)
    if os.path.islink(abs_path):
        sys.exit("Refusing to write to symlink target: {}".format(path))
    if root:
        root_real = os.path.realpath(os.path.abspath(root))
        target_real = os.path.realpath(abs_path)
        try:
            common = os.path.commonpath([root_real, target_real])
        except ValueError:
            common = ""
        if common != root_real:
            sys.exit(
                "Refusing to write outside root {}: {}".format(root, path)
            )
    return abs_path


def cmd_json(args):
    with open(args.manifest, "r", encoding="utf-8") as handle:
        manifest = json.load(handle)
    if not isinstance(manifest, dict):
        sys.exit("Manifest must be a JSON object: {}".format(args.manifest))
    if not manifest:
        print("  skip: {} has no entries".format(args.manifest))
        return

    target_path = assert_safe_target(args.target, args.root)
    target_exists = os.path.exists(target_path)
    target = {}
    if target_exists:
        with open(target_path, "r", encoding="utf-8") as handle:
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

    parent = os.path.dirname(target_path)
    os.makedirs(parent, exist_ok=True)
    if target_exists:
        backup(target_path)
    with open(target_path, "w", encoding="utf-8", newline="\n") as handle:
        json.dump(merged, handle, indent=2, ensure_ascii=False)
        handle.write("\n")
    print("  merge: {} -> {}".format(args.manifest, args.target))


def append_managed_block(existing, block, eol):
    if not existing:
        return block + eol
    separator = eol if existing.endswith("\n") else eol + eol
    return existing + separator + block + eol


def update_managed_block(existing, block, markers, target, eol):
    start_marker, end_marker = markers
    start_count = existing.count(start_marker)
    end_count = existing.count(end_marker)
    if start_count == 0 and end_count == 0:
        return append_managed_block(existing, block, eol)
    if start_count != 1 or end_count != 1:
        sys.exit(
            "Malformed or duplicate managed block markers in {}".format(target)
        )
    start_index = existing.find(start_marker)
    end_index = existing.find(end_marker)
    if end_index <= start_index:
        sys.exit("Malformed managed block markers in {}".format(target))
    return existing[:start_index] + block + existing[end_index + len(end_marker) :]


def write_text_target(path, text, target_exists):
    parent = os.path.dirname(path)
    os.makedirs(parent, exist_ok=True)
    if target_exists:
        backup(path)
    with open(path, "w", encoding="utf-8", newline="") as handle:
        handle.write(text)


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
    target_path = assert_safe_target(args.target, args.root)

    target_exists = os.path.exists(target_path)
    existing = ""
    eol = "\n"
    if target_exists:
        with open(target_path, "r", encoding="utf-8", newline="") as handle:
            existing = handle.read()
        eol = "\r\n" if "\r\n" in existing else "\n"

    body = content.strip("\n").replace("\r\n", "\n").split("\n")
    block = eol.join([start_marker, *body, end_marker])
    markers = (start_marker, end_marker)
    new_text = update_managed_block(existing, block, markers, args.target, eol)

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

    write_text_target(target_path, new_text, target_exists)
    print("  merge: {} -> {}".format(args.manifest, args.target))


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    subparsers = parser.add_subparsers(dest="command", required=True)

    json_parser = subparsers.add_parser("json")
    json_parser.add_argument("--manifest", required=True)
    json_parser.add_argument("--target", required=True)
    json_parser.add_argument("--key", default="")
    json_parser.add_argument("--root", default="")
    json_parser.add_argument("--dry-run", action="store_true")
    json_parser.set_defaults(func=cmd_json)

    toml_parser = subparsers.add_parser("tomlblock")
    toml_parser.add_argument("--manifest", required=True)
    toml_parser.add_argument("--target", required=True)
    toml_parser.add_argument("--name", required=True)
    toml_parser.add_argument("--root", default="")
    toml_parser.add_argument("--dry-run", action="store_true")
    toml_parser.set_defaults(func=cmd_toml)

    args = parser.parse_args()
    args.func(args)


if __name__ == "__main__":
    main()
