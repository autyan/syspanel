# Development Workflow

## Build Modes

- `dev`: used for source preview and debugging; build metadata is shown in the UI
- `prod`: used for normal installs and release packaging; build metadata is hidden

Defaults:

- `./scripts/run-source-preview.sh` writes a `dev` build
- `./scripts/install-local.sh` writes a `prod` build

If you need an installed debug build:

```bash
SYSPANEL_BUILD_CHANNEL=dev ./scripts/install-local.sh
```

## Normal Iteration Loop

1. Keep the daemon running:

```bash
systemctl --user enable --now syspanel.service
```

2. Prefer source preview while changing QML:

```bash
./scripts/run-source-preview.sh
```

By default this starts a compact-first panel-style preview so you can click into the detail popup.

3. Check the installed package in a fresh process:

```bash
./scripts/install-local.sh
./scripts/run-windowed.sh
```

4. Only after that, test the real panel instance.

## Direct Full-Detail Preview

If you want the source preview to open directly as a floating detail window:

```bash
SYSPANEL_PREVIEW_FORMFACTOR=planar \
SYSPANEL_PREVIEW_LOCATION=floating \
SYSPANEL_PREVIEW_SIZE=820x860 \
./scripts/run-source-preview.sh
```

## Plasma Cache Recovery

When the installed package is correct but the panel still shows old QML, the problem is usually `plasmashell` caching rather than `kpackagetool6`.

Narrow recovery:

1. Remove the widget from the panel
2. Run:

```bash
./scripts/clear-syspanel-qmlcache.sh
```

3. Add the widget again

Full fallback:

1. Remove the widget from the panel
2. Run:

```bash
./scripts/reload-plasmashell-qmlcache.sh
```

3. Add the widget again

Use the full shell reload only when the narrow cache clear is not enough.
