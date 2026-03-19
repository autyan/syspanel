#!/usr/bin/env bash
set -euo pipefail

repo_root="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
plasmoid_dir="$repo_root/packages/plasmoid/package"
formfactor="${SYSPANEL_PREVIEW_FORMFACTOR:-horizontal}"
location="${SYSPANEL_PREVIEW_LOCATION:-topedge}"
size="${SYSPANEL_PREVIEW_SIZE:-900x84}"

if ! command -v plasmoidviewer >/dev/null 2>&1; then
  cat <<EOF >&2
plasmoidviewer is not installed.

Official source-preview path:
  plasmoidviewer -a $plasmoid_dir -l "$location" -f "$formfactor" -s "$size"

On Fedora KDE this tool is typically provided by plasma-sdk.
Until it is installed, use:
  ./scripts/install-local.sh
  ./scripts/run-windowed.sh
EOF
  exit 127
fi

build_id="$("$repo_root/scripts/write-build-info.sh" dev)"
echo "Launching source preview with Build ID: $build_id"
echo "Form factor: $formfactor | Location: $location | Size: $size"

exec plasmoidviewer -a "$plasmoid_dir" -l "$location" -f "$formfactor" -s "$size"
