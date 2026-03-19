#!/usr/bin/env bash
set -euo pipefail

plasmoid_root="${HOME}/.local/share/plasma/plasmoids/io.autyan.syspanel/contents/ui"
cache_root="${HOME}/.cache/plasmashell/qmlcache"

if [[ ! -d "${cache_root}" ]]; then
  echo "No plasmashell qmlcache directory found at ${cache_root}"
  exit 0
fi

python3 - "$plasmoid_root" "$cache_root" <<'PY'
from __future__ import annotations

import hashlib
import sys
from pathlib import Path

plasmoid_root = Path(sys.argv[1])
cache_root = Path(sys.argv[2])
targets = [
    plasmoid_root / "main.qml",
    plasmoid_root / "CompactRepresentation.qml",
    plasmoid_root / "FullRepresentation.qml",
    plasmoid_root / "BuildInfo.js",
]

removed = []
for source in targets:
    digest = hashlib.sha1(str(source).encode()).hexdigest()
    for suffix in (".qmlc", ".jsc"):
        candidate = cache_root / f"{digest}{suffix}"
        if candidate.exists():
            candidate.unlink()
            removed.append(candidate)

if removed:
    print("Removed syspanel qmlcache files:")
    for path in removed:
        print(f"  {path}")
else:
    print("No syspanel-specific qmlcache files were present.")
PY

cat <<EOF

Next steps:
  1. Remove the current syspanel instance from the panel
  2. Run this script
  3. Add syspanel again

If Plasma still shows stale UI after that, use:
  ./scripts/reload-plasmashell-qmlcache.sh
EOF
