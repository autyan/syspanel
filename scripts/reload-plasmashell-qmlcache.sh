#!/usr/bin/env bash
set -euo pipefail

cache_root="${HOME}/.cache/plasmashell"
qmlcache_dir="${cache_root}/qmlcache"
timestamp="$(date +%Y%m%d-%H%M%S)"

mkdir -p "${cache_root}"

if [[ -d "${qmlcache_dir}" ]]; then
  mv "${qmlcache_dir}" "${cache_root}/qmlcache.backup-${timestamp}"
  echo "Moved qmlcache to ${cache_root}/qmlcache.backup-${timestamp}"
else
  echo "No qmlcache directory found at ${qmlcache_dir}"
fi

systemctl --user restart plasma-plasmashell.service
systemctl --user is-active plasma-plasmashell.service

cat <<EOF
Plasma shell restarted.

If a syspanel instance still shows stale QML:
  1. Remove it from the panel
  2. Add it again from the widgets list
EOF
