#!/usr/bin/env bash
set -euo pipefail

repo_root="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
plasmoid_dir="$repo_root/packages/plasmoid/package"
build_info_js="$plasmoid_dir/contents/ui/BuildInfo.js"

channel="${1:-dev}"
if [[ "$channel" != "dev" && "$channel" != "prod" ]]; then
  printf 'Unsupported build channel: %s\n' "$channel" >&2
  exit 2
fi
package_version="$(sed -n 's/.*"Version": "\(.*\)".*/\1/p' "$plasmoid_dir/metadata.json" | head -n 1)"
git_head="$(git -C "$repo_root" rev-parse --short HEAD 2>/dev/null || echo nogit)"
built_at="$(date -u +%Y-%m-%dT%H:%M:%SZ)"
build_nonce="$(printf '%s' "$channel-$built_at-$RANDOM-$RANDOM" | sha256sum | cut -c1-8)"
build_id="${channel}-${git_head}-${build_nonce}"
is_dev=false
if [[ "$channel" == "dev" ]]; then
  is_dev=true
fi

cat > "$build_info_js" <<EOF
.pragma library

var channel = "$channel"
var isDev = $is_dev
var buildId = "$build_id"
var packageVersion = "$package_version"
var gitHead = "$git_head"
var builtAt = "$built_at"
EOF

printf '%s\n' "$build_id"
