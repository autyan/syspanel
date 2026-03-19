# Extension Guide

## User-Level Extension

Most customization does not require code changes.

### Change Watched Storage Paths

Use the config page or edit:

- `~/.config/syspanel/config.yaml`

Key:

- `storage_watch`

### Change Watched Services

Edit:

- `~/.config/syspanel/config.yaml`

Key:

- `services_watch`

Example:

```yaml
services_watch:
  - docker.service
  - containerd.service
  - bluetooth.service
```

### Add Custom Cards

Edit:

- `~/.config/syspanel/config.yaml`

Key:

- `custom_cards`

Example:

```yaml
custom_cards:
  - name: Docker Context
    command: docker context show
  - name: Libvirt Guests
    command: virsh list --name
```

## Developer Extension

### Add A New Snapshot Section

1. Extend `Sampler.build_snapshot()` in [syspaneld.py](/home/autyan/SourceCode/syspanel/packages/daemon/syspaneld.py).
2. Add sampling helpers near the related domain functions.
3. Keep runtime output JSON-serializable and stable.
4. Decide whether the new data should appear in:
   - compact summary
   - hover tooltip
   - existing tabs
   - a new tab

### Add A New Tab

1. Add a tab spec in [FullRepresentation.qml](/home/autyan/SourceCode/syspanel/packages/plasmoid/package/contents/ui/FullRepresentation.qml).
2. Add a `Component` for the page body.
3. Route it in the `Loader.sourceComponent` switch.
4. If needed, add config support in:
   - [config.example.yaml](/home/autyan/SourceCode/syspanel/configs/config.example.yaml)
   - [ConfigGeneral.qml](/home/autyan/SourceCode/syspanel/packages/plasmoid/package/contents/ui/config/ConfigGeneral.qml)
   - [syspaneld.py](/home/autyan/SourceCode/syspanel/packages/daemon/syspaneld.py)

### Add A New Compact Field

1. Extend `build_summary()` in [syspaneld.py](/home/autyan/SourceCode/syspanel/packages/daemon/syspaneld.py).
2. Add the new field name to `compact.fields` handling.
3. Teach [CompactRepresentation.qml](/home/autyan/SourceCode/syspanel/packages/plasmoid/package/contents/ui/CompactRepresentation.qml) how to color or label it if necessary.

## Guardrails

- Keep sampling in Python, not in QML
- Keep compact output width-stable
- Prefer tabs over growing the popup wider
- Avoid per-frame polling or animations for system data
- Prefer schema changes that remain readable in plain JSON
