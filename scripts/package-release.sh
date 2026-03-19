#!/usr/bin/env bash
set -euo pipefail

repo_root="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
version="$(sed -n 's/.*"Version": "\(.*\)".*/\1/p' "$repo_root/packages/plasmoid/package/metadata.json" | head -n 1)"
dist_dir="$repo_root/dist"
stage_dir="$dist_dir/syspanel-$version"
plasmoid_archive="$dist_dir/io.autyan.syspanel-$version.plasmoid"
bundle_archive="$dist_dir/syspanel-$version.tar.gz"

rm -rf "$stage_dir"
mkdir -p "$dist_dir"

"$repo_root/scripts/write-build-info.sh" prod >/dev/null

mkdir -p "$stage_dir"
cp "$repo_root/README.md" "$stage_dir/"
cp -a "$repo_root/configs" "$stage_dir/"
mkdir -p "$stage_dir/docs"
cp "$repo_root/docs/design.md" "$stage_dir/docs/"
cp "$repo_root/docs/hardware.md" "$stage_dir/docs/"
cp "$repo_root/docs/extension.md" "$stage_dir/docs/"
cp "$repo_root/docs/release.md" "$stage_dir/docs/"
cp "$repo_root/docs/workflow.md" "$stage_dir/docs/"
mkdir -p "$stage_dir/packages"
cp -a "$repo_root/packages/daemon" "$stage_dir/packages/"
cp -a "$repo_root/packages/plasmoid" "$stage_dir/packages/"
mkdir -p "$stage_dir/packaging"
cp -a "$repo_root/packaging/systemd" "$stage_dir/packaging/"
mkdir -p "$stage_dir/scripts"
cp "$repo_root/scripts/install-local.sh" "$stage_dir/scripts/"
cp "$repo_root/scripts/write-build-info.sh" "$stage_dir/scripts/"

rm -f "$plasmoid_archive" "$bundle_archive"

(
  cd "$repo_root/packages/plasmoid/package"
  zip -qr "$plasmoid_archive" .
)

tar -C "$dist_dir" -czf "$bundle_archive" "syspanel-$version"

printf 'Created:\n'
printf '  %s\n' "$plasmoid_archive"
printf '  %s\n' "$bundle_archive"
