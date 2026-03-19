# syspanel

`syspanel` is a personal KDE Plasma 6 widget for system status at a glance.

It replaces a text-only command-output setup with:

- a compact panel summary
- a lightweight hover tooltip
- a click-first detail popup
- a local Python sampler daemon

## Development Purpose

This project exists to support one specific desktop workflow:

- Fedora KDE / Plasma 6
- Wayland
- small always-visible panel footprint
- text-first detail view instead of charts
- personally selected services, disks, and custom commands

It is intentionally opinionated and personal, not a general-purpose product.

## Current Features

- Compact summary for CPU, RAM, GPU, VRAM, and network-ready status lines
- Hover tooltip with quick summary, thermal highlights, and network status
- Click popup with tabs for:
  - Overview
  - Performance
  - Network
  - Processes
  - Storage
  - Services
  - Custom
- User config for refresh interval, compact font size, default tab, watched storage paths, and watched services
- Local sampler daemon writing runtime JSON snapshots
- Service-state tracking for on-demand services such as Docker and virtualization
- Focused temperature reporting for CPU, GPU, VRAM, and SSD sensors when the hardware exposes them

## Quick Install

From the repo root:

```bash
./scripts/install-local.sh
systemctl --user enable --now syspanel.service
```

Then add `syspanel` from the Plasma widget picker.

## Dev And Prod

- `dev` builds are for preview and debugging; developer metadata is visible in the UI
- `prod` builds are for normal use; developer metadata is hidden

Defaults:

- `./scripts/run-source-preview.sh` uses `dev`
- `./scripts/install-local.sh` uses `prod`

## Documentation

- [Architecture](./docs/design.md)
- [Development Workflow](./docs/workflow.md)
- [Hardware Notes](./docs/hardware.md)
- [Extension Guide](./docs/extension.md)
- [Release, Packaging, And Install](./docs/release.md)
