# Hardware And Platform Notes

## Target Platform

`syspanel` is built for the author's Fedora KDE environment:

- Fedora KDE Spin / Workstation with Plasma 6
- Wayland session
- `systemd --user`
- local `kpackagetool6`, `plasmawindowed`, and optionally `plasmoidviewer`

It is tuned for this setup first. It is not tested as a generic cross-distro widget product.

## Sensor Sources

The daemon reads directly from local system interfaces:

- CPU and memory: `/proc/stat`, `/proc/meminfo`, `os.getloadavg()`
- CPU frequency: `/sys/devices/system/cpu/cpu0/cpufreq/scaling_cur_freq`
- Network: `/proc/net/route`, `/proc/net/dev`
- Storage usage: `shutil.disk_usage()`
- Thermal sensors: `/sys/class/hwmon`, fallback `/sys/class/thermal`
- GPU and VRAM: `/sys/class/drm/card*/device/*`
- Processes: `ps`
- Services: `systemctl show`

## Hardware Limitations

### GPU And VRAM

Current GPU and VRAM sampling is designed around Linux sysfs paths exposed by DRM devices and works best on hardware that exposes:

- `gpu_busy_percent`
- `mem_info_vram_used`
- `mem_info_vram_total`
- GPU temperature through `hwmon`

If these files are not present, GPU metrics fall back to zero values.

### Temperature Sensors

Focused thermal labels depend on what the machine exposes in `hwmon`.

- CPU temperature works best with `k10temp`, `coretemp`, or `zenpower`
- GPU and VRAM temperature work best with `amdgpu`
- SSD temperature works best with `nvme` or SSD `hwmon` entries
- RAM temperature only appears if the platform exposes DIMM or memory temperature sensors such as `spd5118`, `jc42`, or similar labels

If RAM temperature is not exported by the platform, `syspanel` cannot invent it.

### Services

Service monitoring only covers units listed in `services_watch`.

- system services are checked first
- if not found, the daemon tries the matching user service
- socket-activated services may show as `standby` or `inactive` depending on how their units are configured

### Network

Network rates are sampled from the interface behind the default route. If the system has no default route or frequently changes uplink interfaces, the displayed interface may not match every workflow.

## Operational Limits

- No root access is assumed
- No vendor SDKs are used
- No historical database is used; history is a short JSONL ring
- The widget prefers text-first density over graphs
