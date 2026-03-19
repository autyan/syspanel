#!/usr/bin/env bash
set -euo pipefail

repo_root="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
plasmoid_dir="$repo_root/packages/plasmoid/package"
daemon_src="$repo_root/packages/daemon/syspaneld.py"
target_bin="$HOME/.local/bin/syspaneld"
target_config_dir="$HOME/.config/syspanel"
target_config="$target_config_dir/config.yaml"
target_unit_dir="$HOME/.config/systemd/user"
target_unit="$target_unit_dir/syspanel.service"

build_channel="${SYSPANEL_BUILD_CHANNEL:-prod}"
build_id="$("$repo_root/scripts/write-build-info.sh" "$build_channel")"

mkdir -p "$HOME/.local/bin" "$target_config_dir" "$target_unit_dir"
install -m 0755 "$daemon_src" "$target_bin"

if [[ ! -f "$target_config" ]]; then
  install -m 0644 "$repo_root/configs/config.example.yaml" "$target_config"
fi

install -m 0644 "$repo_root/packaging/systemd/syspanel.service" "$target_unit"

if kpackagetool6 --list --type Plasma/Applet | rg -q '^io\.autyan\.syspanel$'; then
  kpackagetool6 --type Plasma/Applet --upgrade "$plasmoid_dir"
else
  kpackagetool6 --type Plasma/Applet --install "$plasmoid_dir"
fi

systemctl --user daemon-reload

cat <<EOF
Local install complete.
Build ID: $build_id
Build channel: $build_channel

Next steps:
  systemctl --user enable --now syspanel.service
  syspaneld sample
  ./scripts/run-source-preview.sh        # preferred UI loop when plasmoidviewer is available
  ./scripts/run-windowed.sh              # preview the installed package in a fresh process
  ./scripts/clear-syspanel-qmlcache.sh   # narrow cache reset for stale panel instances
  ./scripts/reload-plasmashell-qmlcache.sh   # full fallback if Plasma is still serving stale QML
  Add the "syspanel" widget from Plasma widgets list
EOF
