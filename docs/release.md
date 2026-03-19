# Release, Packaging, And Install

## Build Channels

`syspanel` now distinguishes two channels:

- `dev`: preview and debugging builds; developer metadata is visible in the UI
- `prod`: release builds; developer metadata is hidden from the UI

Defaults:

- `./scripts/run-source-preview.sh` writes a `dev` build
- `./scripts/install-local.sh` writes a `prod` build unless overridden

If you need an installed debug build:

```bash
SYSPANEL_BUILD_CHANNEL=dev ./scripts/install-local.sh
```

## Packaging

Create release artifacts from the repo root:

```bash
./scripts/package-release.sh
```

This writes release files into `dist/`:

- `io.autyan.syspanel-<version>.plasmoid`
- `syspanel-<version>.tar.gz`

The `.plasmoid` file contains the widget package only.  
The `.tar.gz` bundle contains the widget, daemon, service unit, config example, and install script.

## Local Install From The Repo

```bash
./scripts/install-local.sh
systemctl --user enable --now syspanel.service
```

Then add `syspanel` from the Plasma widget picker.

## Install From A Release Bundle

1. Extract `syspanel-<version>.tar.gz`
2. `cd` into the extracted directory
3. Run:

```bash
./scripts/install-local.sh
systemctl --user enable --now syspanel.service
```

## Widget-Only Install

If you only want the plasmoid package, install the `.plasmoid` archive with:

```bash
kpackagetool6 --type Plasma/Applet --install io.autyan.syspanel-<version>.plasmoid
```

That is not enough for normal use by itself, because `syspanel` also expects:

- `syspaneld` in `~/.local/bin`
- the user service in `~/.config/systemd/user`
- `~/.config/syspanel/config.yaml`

## Updating An Existing Local Install

```bash
./scripts/install-local.sh
systemctl --user daemon-reload
systemctl --user restart syspanel.service
```

If Plasma keeps serving stale QML after an update:

1. Remove the widget from the panel
2. Run `./scripts/clear-syspanel-qmlcache.sh`
3. Add the widget again

Use the full `reload-plasmashell-qmlcache.sh` flow only as the fallback.
