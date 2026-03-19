#!/usr/bin/env python3
from __future__ import annotations

import sys
from pathlib import Path
from typing import Any

import yaml


CONFIG_PATH = Path.home() / ".config" / "syspanel" / "config.yaml"
DEFAULT_STORAGE_PATHS = ["/", str(Path.home())]


def load_config() -> dict[str, Any]:
    if not CONFIG_PATH.exists():
        return {}
    data = yaml.safe_load(CONFIG_PATH.read_text()) or {}
    if not isinstance(data, dict):
        raise ValueError("config root must be a mapping")
    return data


def normalize_storage_paths(values: list[str]) -> list[str]:
    items: list[str] = []
    seen: set[str] = set()
    for raw in values:
        path_text = str(raw).strip()
        if not path_text:
            continue
        normalized = str(Path(path_text).expanduser())
        if normalized in seen:
            continue
        seen.add(normalized)
        items.append(normalized)
    return items or DEFAULT_STORAGE_PATHS.copy()


def command_read_storage_paths() -> int:
    data = load_config()
    paths = normalize_storage_paths(list(data.get("storage_watch", DEFAULT_STORAGE_PATHS)))
    print("\n".join(paths))
    return 0


def command_write_storage_paths(args: list[str]) -> int:
    data = load_config()
    data["storage_watch"] = normalize_storage_paths(args)
    CONFIG_PATH.parent.mkdir(parents=True, exist_ok=True)
    CONFIG_PATH.write_text(yaml.safe_dump(data, sort_keys=False, allow_unicode=False), encoding="utf-8")
    print("\n".join(data["storage_watch"]))
    return 0


def main(argv: list[str]) -> int:
    if len(argv) < 2:
        print("usage: syspanel-config-helper.py <command> [args...]", file=sys.stderr)
        return 2

    command = argv[1]
    try:
        if command == "read-storage-paths":
            return command_read_storage_paths()
        if command == "write-storage-paths":
            return command_write_storage_paths(argv[2:])
        print(f"unknown command: {command}", file=sys.stderr)
        return 2
    except Exception as exc:
        print(str(exc), file=sys.stderr)
        return 1


if __name__ == "__main__":
    raise SystemExit(main(sys.argv))
