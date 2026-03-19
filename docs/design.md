# Architecture

## Scope

`syspanel` is a personal Plasma 6 widget composed of:

- one compact panel representation
- one lightweight tooltip surface
- one click-expanded detail popup
- one local Python sampler daemon

The design goal is fast local visibility, not a generic monitoring product.

## Runtime Layout

### Plasmoid

Location:

- [packages/plasmoid/package](/home/autyan/SourceCode/syspanel/packages/plasmoid/package)

Responsibilities:

- render compact summary in the panel
- render hover tooltip text
- render the tabbed detail popup
- read snapshot data from the runtime directory
- expose personal configuration

### Daemon

Location:

- [packages/daemon/syspaneld.py](/home/autyan/SourceCode/syspanel/packages/daemon/syspaneld.py)

Responsibilities:

- sample local machine state
- write `snapshot.json` atomically
- write `summary.txt`
- maintain short JSONL history
- respect user config for storage paths, watched services, and custom cards

## Runtime Files

Runtime directory:

- `${XDG_RUNTIME_DIR}/syspanel/snapshot.json`
- `${XDG_RUNTIME_DIR}/syspanel/summary.txt`
- `${XDG_RUNTIME_DIR}/syspanel/history.jsonl`

User config:

- `~/.config/syspanel/config.yaml`

## Snapshot Sections

Current snapshot structure includes:

- `summary`
- `cpu`
- `memory`
- `gpu`
- `thermal`
- `network`
- `storage`
- `processes`
- `services`
- `custom`
- `config`

## UI Model

### Compact

- width-constrained
- stable text-first summary
- optimized for top-panel usage

### Hover

- no heavy rendering
- quick status lines only
- suitable for short dwell time

### Click Popup

- primary interaction surface
- tabbed content instead of one oversized page
- one or two columns depending on available width
- popup sizing delegated to Plasma, with content-driven preferred size

## Design Constraints

- system probing stays in Python, not in QML
- compact line must remain readable at panel scale
- charts are intentionally out of scope for the current release
- popup layout favors text density and top-aligned cards
- service and storage sections are driven by config, not hard-coded UI state
