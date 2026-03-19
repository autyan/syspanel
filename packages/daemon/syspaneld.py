#!/usr/bin/env python3
from __future__ import annotations

import argparse
import json
import os
import shutil
import subprocess
import sys
import time
from dataclasses import dataclass, field
from pathlib import Path
from typing import Any

import yaml


RUNTIME_DIR = Path(os.environ.get("XDG_RUNTIME_DIR", "/tmp")) / "syspanel"
CONFIG_PATH = Path.home() / ".config" / "syspanel" / "config.yaml"
DEFAULT_HISTORY_LIMIT = 300


DEFAULT_CONFIG: dict[str, Any] = {
    "poll_interval_ms": 1000,
    "compact": {
        "fields": ["cpu", "memory", "gpu", "vram"],
        "max_width_mode": "normal",
    },
    "hover": {
        "enabled": True,
        "sections": ["summary", "thermal", "network"],
    },
    "panel": {
        "default_tab": "overview",
        "enabled_tabs": [
            "overview",
            "performance",
            "network",
            "processes",
            "storage",
            "services",
            "custom",
        ],
    },
    "storage_watch": ["/", str(Path.home())],
    "services_watch": [
        "docker.service",
        "virtqemud.service",
        "containerd.service",
        "bluetooth.service",
        "waydroid-container.service",
    ],
    "custom_cards": [],
}


def deep_merge(base: dict[str, Any], override: dict[str, Any]) -> dict[str, Any]:
    out = dict(base)
    for key, value in override.items():
        if isinstance(value, dict) and isinstance(out.get(key), dict):
            out[key] = deep_merge(out[key], value)
        else:
            out[key] = value
    return out


def load_config(path: Path = CONFIG_PATH) -> dict[str, Any]:
    if not path.exists():
        return DEFAULT_CONFIG
    try:
        data = yaml.safe_load(path.read_text()) or {}
    except Exception as exc:
        return deep_merge(DEFAULT_CONFIG, {"config_error": str(exc)})
    if not isinstance(data, dict):
        return deep_merge(DEFAULT_CONFIG, {"config_error": "config root must be a mapping"})
    return deep_merge(DEFAULT_CONFIG, data)


def write_atomic(path: Path, text: str) -> None:
    path.parent.mkdir(parents=True, exist_ok=True)
    tmp = path.with_suffix(path.suffix + ".tmp")
    tmp.write_text(text)
    tmp.replace(path)


def run_cmd(command: list[str], timeout: float = 1.5) -> str:
    try:
        result = subprocess.run(
            command,
            check=False,
            capture_output=True,
            text=True,
            timeout=timeout,
        )
    except Exception:
        return ""
    return (result.stdout or "").strip()


def run_cmd_lines(command: list[str], timeout: float = 1.5) -> list[str]:
    output = run_cmd(command, timeout=timeout)
    if not output:
        return []
    return [line for line in output.splitlines() if line.strip()]


def parse_systemctl_show(raw: str) -> dict[str, str]:
    out: dict[str, str] = {}
    for line in raw.splitlines():
        if "=" not in line:
            continue
        key, value = line.split("=", 1)
        out[key] = value
    return out


def systemctl_show(name: str, user: bool = False) -> dict[str, str]:
    command = ["systemctl"]
    if user:
        command.append("--user")
    command.extend(
        [
            "show",
            name,
            "--property=Id,LoadState,ActiveState,SubState,UnitFileState,TriggeredBy",
            "--no-pager",
        ]
    )
    return parse_systemctl_show(run_cmd(command, timeout=1.5))


def classify_unit_status(
    active_state: str,
    unit_file_state: str,
    trigger_states: list[dict[str, str]],
) -> tuple[str, str]:
    if active_state == "active":
        return ("active", "active")
    if active_state in {"activating", "reloading", "deactivating"}:
        return ("transition", active_state)
    if active_state == "failed":
        return ("failed", "failed")
    if any(trigger.get("active_state") == "active" for trigger in trigger_states):
        return ("standby", "standby")
    if unit_file_state in {"enabled", "enabled-runtime", "static", "indirect", "generated"}:
        return ("standby", "standby")
    return ("inactive", active_state or "inactive")


def pick_default_iface() -> str:
    route_path = Path("/proc/net/route")
    if not route_path.exists():
        return ""
    lines = route_path.read_text().splitlines()[1:]
    for line in lines:
        parts = line.split()
        if len(parts) >= 2 and parts[1] == "00000000":
            return parts[0]
    return ""


def read_first_line(path: Path) -> str:
    try:
        return path.read_text().strip().splitlines()[0]
    except Exception:
        return ""


def clamp(value: float, low: float, high: float) -> float:
    return max(low, min(high, value))


def format_bytes_gib(value: int) -> float:
    return round(value / 1024 / 1024 / 1024, 1)


def format_bytes_mib(value: int) -> float:
    return round(value / 1024 / 1024, 1)


def percent(value: float | int | None) -> float:
    if value is None:
        return 0.0
    return round(clamp(float(value), 0.0, 100.0), 1)


def fmt_rate(value: float) -> str:
    units = ["B/s", "KiB/s", "MiB/s", "GiB/s"]
    size = float(max(value, 0.0))
    for unit in units:
        if size < 1024 or unit == units[-1]:
            if unit == "B/s":
                return f"{int(size)} {unit}"
            return f"{size:.1f} {unit}"
        size /= 1024.0
    return "0 B/s"


def fmt_bool(ok: bool) -> str:
    return "OK" if ok else "N/A"


def parse_meminfo() -> dict[str, int]:
    info: dict[str, int] = {}
    for line in Path("/proc/meminfo").read_text().splitlines():
        if ":" not in line:
            continue
        key, value = line.split(":", 1)
        info[key.strip()] = int(value.strip().split()[0])
    return info


def normalize_storage_paths(paths: list[Any]) -> list[str]:
    normalized: list[str] = []
    seen: set[str] = set()
    for raw in paths:
        path_text = str(raw).strip()
        if not path_text:
            continue
        normalized_path = str(Path(path_text).expanduser())
        if normalized_path in seen:
            continue
        seen.add(normalized_path)
        normalized.append(normalized_path)
    return normalized or ["/", str(Path.home())]


def storage_label(path_text: str) -> str:
    path = Path(path_text).expanduser()
    if path == Path("/"):
        return "Root"
    if path == Path.home():
        return "Home"
    return path.name or str(path)


def sample_storage(paths: list[Any]) -> dict[str, Any]:
    items = []
    for mount in normalize_storage_paths(paths):
        try:
            usage = shutil.disk_usage(mount)
        except Exception:
            continue
        used = usage.total - usage.free
        items.append(
            {
                "label": storage_label(mount),
                "path": mount,
                "used_gib": format_bytes_gib(used),
                "free_gib": format_bytes_gib(usage.free),
                "total_gib": format_bytes_gib(usage.total),
                "used_percent": percent(used / usage.total * 100 if usage.total else 0.0),
            }
        )
    return {"items": items}


def prettify_sensor_text(value: str) -> str:
    text = value.replace("_", " ").strip()
    if not text:
        return ""
    if text.lower().startswith("tccd"):
        suffix = text[4:].strip()
        return "CPU CCD" + (suffix if suffix else "")
    words = []
    for word in text.split():
        upper = word.upper()
        if upper in {"CPU", "GPU", "SSD", "RAM", "VRAM", "NVME"}:
            words.append(upper)
        else:
            words.append(word.capitalize())
    return " ".join(words)


def classify_hwmon_sensor(chip_name: str, label: str) -> tuple[str, str, int]:
    chip = chip_name.lower()
    sensor_label = label.lower()

    if "amdgpu" in chip:
        if sensor_label == "junction":
            return ("gpu", "GPU", 100)
        if sensor_label == "edge":
            return ("gpu", "GPU Edge", 90)
        if sensor_label == "mem":
            return ("memory", "VRAM", 95)
        return ("gpu", "GPU", 80)

    if any(token in chip for token in ("k10temp", "coretemp", "zenpower")):
        if sensor_label in {"tctl", "tdie", "package id 0"}:
            return ("cpu", "CPU", 100)
        if sensor_label.startswith("tccd"):
            return ("cpu-extra", prettify_sensor_text(sensor_label), 70)
        return ("cpu", "CPU", 80)

    if any(token in chip for token in ("nvme", "ssd")):
        if sensor_label in {"", "composite"}:
            return ("ssd", "SSD", 100)
        return ("ssd", "SSD " + prettify_sensor_text(sensor_label), 80)

    if any(token in chip for token in ("spd5118", "jc42", "dimm")) or any(
        token in sensor_label for token in ("dimm", "sodimm", "dram", "ram")
    ):
        return ("memory", "RAM", 100)

    if "mem" in sensor_label:
        return ("memory", "Memory", 70)

    return ("other", prettify_sensor_text(label or chip_name) or "Sensor", 10)


def thermal_sort_key(item: dict[str, Any]) -> tuple[int, float, str]:
    priority_order = {
        "cpu": 0,
        "gpu": 1,
        "memory": 2,
        "ssd": 3,
        "cpu-extra": 4,
        "other": 5,
    }
    return (priority_order.get(str(item.get("category")), 9), -float(item.get("celsius", 0.0)), str(item.get("name", "")))


def sample_thermal() -> dict[str, Any]:
    items = []
    for hwmon_dir in sorted(Path("/sys/class/hwmon").glob("hwmon*")):
        chip_name = read_first_line(hwmon_dir / "name") or hwmon_dir.name
        for temp_path in sorted(hwmon_dir.glob("temp*_input")):
            try:
                milli = int(temp_path.read_text().strip())
            except Exception:
                continue
            sensor_name = temp_path.stem.replace("_input", "")
            label = read_first_line(hwmon_dir / f"{sensor_name}_label")
            category, display_name, priority = classify_hwmon_sensor(chip_name, label)
            items.append(
                {
                    "name": display_name,
                    "celsius": round(milli / 1000.0, 1),
                    "category": category,
                    "source": chip_name,
                    "label": label,
                    "priority": priority,
                }
            )

    if not items:
        thermal_root = Path("/sys/class/thermal")
        for temp_path in sorted(thermal_root.glob("thermal_zone*/temp")):
            try:
                milli = int(temp_path.read_text().strip())
            except Exception:
                continue
            zone = temp_path.parent
            item_type = read_first_line(zone / "type") or zone.name
            items.append(
                {
                    "name": prettify_sensor_text(item_type) or zone.name,
                    "celsius": round(milli / 1000.0, 1),
                    "category": "other",
                    "source": zone.name,
                    "label": item_type,
                    "priority": 10,
                }
            )

    sorted_items = sorted(items, key=thermal_sort_key)
    focus_items = []
    for category in ("cpu", "gpu", "memory", "ssd"):
        candidates = [item for item in sorted_items if item.get("category") == category]
        if not candidates:
            continue
        best = sorted(candidates, key=lambda item: (-int(item.get("priority", 0)), -float(item.get("celsius", 0.0))))[0]
        focus_items.append({key: value for key, value in best.items() if key != "priority"})

    max_temp = max((float(item["celsius"]) for item in sorted_items), default=0.0)
    return {
        "items": [{key: value for key, value in item.items() if key != "priority"} for item in sorted_items[:12]],
        "focus_items": focus_items,
        "max_celsius": max_temp,
    }


def sample_gpu() -> dict[str, Any]:
    best: dict[str, Any] | None = None
    for busy_path in sorted(Path("/sys/class/drm").glob("card*/device/gpu_busy_percent")):
        card_dir = busy_path.parent.parent
        card = card_dir.name
        busy = percent(read_first_line(busy_path) or 0.0)
        used_path = card_dir / "device" / "mem_info_vram_used"
        total_path = card_dir / "device" / "mem_info_vram_total"
        try:
            vram_total = int(read_first_line(total_path) or "0")
        except ValueError:
            vram_total = 0
        try:
            vram_used = int(read_first_line(used_path) or "0")
        except ValueError:
            vram_used = 0
        hwmons = list((card_dir / "device" / "hwmon").glob("hwmon*/temp1_input"))
        gpu_temp = 0.0
        if hwmons:
            try:
                gpu_temp = round(int(read_first_line(hwmons[0]) or "0") / 1000.0, 1)
            except Exception:
                gpu_temp = 0.0
        candidate = {
            "card": card,
            "busy_percent": busy,
            "vram_used_gib": format_bytes_gib(vram_used),
            "vram_total_gib": format_bytes_gib(vram_total),
            "temperature_celsius": gpu_temp,
        }
        if best is None or candidate["vram_total_gib"] > best["vram_total_gib"]:
            best = candidate
    if best is None:
        return {
            "card": "",
            "busy_percent": 0.0,
            "vram_used_gib": 0.0,
            "vram_total_gib": 0.0,
            "temperature_celsius": 0.0,
        }
    return best


def sample_processes(max_items: int) -> dict[str, Any]:
    cpu_out = run_cmd(["ps", "-eo", "pid=,comm=,%cpu=,%mem=", "--sort=-%cpu"], timeout=2.0)
    mem_out = run_cmd(["ps", "-eo", "pid=,comm=,%cpu=,%mem=", "--sort=-%mem"], timeout=2.0)
    ignored_commands = {"ps", "bash", "zsh", "systemctl"}
    self_pid = os.getpid()

    def parse_table(raw: str) -> list[dict[str, Any]]:
        items = []
        for line in raw.splitlines():
            parts = line.split(None, 3)
            if len(parts) != 4:
                continue
            pid, command, cpu, mem = parts
            pid_int = int(pid)
            if pid_int == self_pid or command in ignored_commands:
                continue
            items.append(
                {
                    "pid": pid_int,
                    "command": command,
                    "cpu_percent": round(float(cpu), 1),
                    "mem_percent": round(float(mem), 1),
                }
            )
            if len(items) >= max_items:
                break
        return items

    return {
        "top_cpu": parse_table(cpu_out),
        "top_mem": parse_table(mem_out),
    }


def sample_services(names: list[str]) -> dict[str, Any]:
    items = []
    for name in names:
        if not name:
            continue
        scope = "system"
        unit = systemctl_show(name, user=False)
        if unit.get("LoadState") == "not-found":
            user_unit = systemctl_show(name, user=True)
            if user_unit.get("LoadState") != "not-found":
                scope = "user"
                unit = user_unit

        trigger_names = [item for item in unit.get("TriggeredBy", "").split() if item]
        trigger_states = []
        for trigger_name in trigger_names:
            trigger = systemctl_show(trigger_name, user=(scope == "user"))
            trigger_states.append(
                {
                    "name": trigger_name,
                    "active_state": trigger.get("ActiveState", "unknown"),
                    "unit_file_state": trigger.get("UnitFileState", ""),
                }
            )

        load_state = unit.get("LoadState", "unknown")
        active_state = unit.get("ActiveState", "unknown")
        sub_state = unit.get("SubState", "")
        unit_file_state = unit.get("UnitFileState", "")
        if load_state == "not-found":
            status_class = "missing"
            display_state = "missing"
        else:
            status_class, display_state = classify_unit_status(active_state, unit_file_state, trigger_states)

        detail_parts = [display_state]
        if unit_file_state:
            detail_parts.append(unit_file_state)
        if sub_state and sub_state not in {active_state, display_state}:
            detail_parts.append(sub_state)
        if trigger_states and status_class == "standby":
            active_triggers = [trigger["name"] for trigger in trigger_states if trigger.get("active_state") == "active"]
            if active_triggers:
                detail_parts.append("via " + ", ".join(active_triggers))
            else:
                detail_parts.append("triggered")
        items.append(
            {
                "name": name,
                "scope": scope,
                "load_state": load_state,
                "active_state": active_state,
                "sub_state": sub_state,
                "unit_file_state": unit_file_state,
                "triggered_by": trigger_names,
                "trigger_states": trigger_states,
                "status_class": status_class,
                "display_state": display_state,
                "detail_text": " | ".join(part for part in detail_parts if part),
            }
        )
    return {"items": items}


def sample_custom(cards: list[Any]) -> dict[str, Any]:
    items = []
    for entry in cards:
        if not isinstance(entry, dict):
            continue
        name = str(entry.get("name", "")).strip()
        command = str(entry.get("command", "")).strip()
        if not name or not command:
            continue
        output = run_cmd(["bash", "-lc", command], timeout=float(entry.get("timeout_s", 1.0)))
        items.append(
            {
                "name": name,
                "command": command,
                "output": output,
            }
        )
    return {"items": items}


@dataclass
class SamplerState:
    cpu_total: int | None = None
    cpu_idle: int | None = None
    network_prev: dict[str, tuple[int, int, float]] = field(default_factory=dict)
    iface: str = ""


class Sampler:
    def __init__(self, config: dict[str, Any]) -> None:
        self.config = config
        self.state = SamplerState(iface=pick_default_iface())

    def sample_cpu(self) -> dict[str, Any]:
        fields = Path("/proc/stat").read_text().splitlines()[0].split()
        values = [int(v) for v in fields[1:9]]
        total = sum(values)
        idle = values[3] + values[4]
        cpu_percent = 0.0
        if self.state.cpu_total is not None and self.state.cpu_idle is not None:
            dt = total - self.state.cpu_total
            di = idle - self.state.cpu_idle
            if dt > 0:
                cpu_percent = percent((100.0 * (dt - di)) / dt)
        self.state.cpu_total = total
        self.state.cpu_idle = idle

        load1, load5, load15 = os.getloadavg()
        freq_cur = read_first_line(Path("/sys/devices/system/cpu/cpu0/cpufreq/scaling_cur_freq"))
        freq_mhz = round(int(freq_cur) / 1000.0, 0) if freq_cur.isdigit() else 0
        return {
            "usage_percent": cpu_percent,
            "loadavg": [round(load1, 2), round(load5, 2), round(load15, 2)],
            "frequency_mhz": freq_mhz,
        }

    def sample_memory(self) -> dict[str, Any]:
        info = parse_meminfo()
        total = info.get("MemTotal", 0)
        available = info.get("MemAvailable", 0)
        used = total - available
        swap_total = info.get("SwapTotal", 0)
        swap_free = info.get("SwapFree", 0)
        swap_used = swap_total - swap_free
        return {
            "used_gib": round(used / 1024 / 1024, 1),
            "total_gib": round(total / 1024 / 1024, 1),
            "used_percent": percent(used / total * 100 if total else 0.0),
            "swap_used_gib": round(swap_used / 1024 / 1024, 1),
            "swap_total_gib": round(swap_total / 1024 / 1024, 1),
        }


    def sample_network(self, interval_ms: int) -> dict[str, Any]:
        iface = self.state.iface or pick_default_iface()
        if not iface:
            return {"interface": "", "rx_rate_bps": 0.0, "tx_rate_bps": 0.0}

        for line in Path("/proc/net/dev").read_text().splitlines()[2:]:
            name, data = line.split(":", 1)
            name = name.strip()
            if name != iface:
                continue
            parts = data.split()
            rx_bytes = int(parts[0])
            tx_bytes = int(parts[8])
            now = time.time()
            rx_rate = 0.0
            tx_rate = 0.0
            if iface in self.state.network_prev:
                prev_rx, prev_tx, prev_ts = self.state.network_prev[iface]
                dt = max(now - prev_ts, interval_ms / 1000.0)
                rx_rate = (rx_bytes - prev_rx) / dt
                tx_rate = (tx_bytes - prev_tx) / dt
            self.state.network_prev[iface] = (rx_bytes, tx_bytes, now)
            return {
                "interface": iface,
                "rx_rate_bps": round(rx_rate, 1),
                "tx_rate_bps": round(tx_rate, 1),
                "rx_rate_human": fmt_rate(rx_rate),
                "tx_rate_human": fmt_rate(tx_rate),
            }
        return {"interface": iface, "rx_rate_bps": 0.0, "tx_rate_bps": 0.0}

    def build_summary(self, snapshot: dict[str, Any]) -> dict[str, Any]:
        fields = self.config.get("compact", {}).get("fields", [])
        segments = []

        cpu = snapshot["cpu"]
        memory = snapshot["memory"]
        gpu = snapshot["gpu"]
        network = snapshot["network"]

        mapping = {
            "cpu": {"label": "CPU", "value": f"{cpu['usage_percent']:.1f}%"},
            "memory": {"label": "RAM", "value": f"{memory['used_gib']:.1f}/{memory['total_gib']:.1f}G"},
            "gpu": {"label": "GPU", "value": f"{gpu['busy_percent']:.1f}%"},
            "vram": {"label": "VRAM", "value": f"{gpu['vram_used_gib']:.1f}/{gpu['vram_total_gib']:.1f}G"},
            "net": {"label": "NET", "value": f"{network['rx_rate_human']} ↓"},
        }

        for field_name in fields:
            item = mapping.get(field_name)
            if item:
                segments.append(item)

        hover_lines = [
            f"Load {cpu['loadavg'][0]:.2f} / {cpu['loadavg'][1]:.2f} / {cpu['loadavg'][2]:.2f}",
            f"NET {network['tx_rate_human']} up  {network['rx_rate_human']} down",
        ]
        thermal = snapshot["thermal"]
        if thermal["max_celsius"] > 0:
            hover_lines.append(f"THERMAL max {thermal['max_celsius']:.1f}C")
        focus_items = thermal.get("focus_items", [])
        if focus_items:
            hover_lines.append(
                "TEMP " + " | ".join(f"{item['name']} {item['celsius']:.1f}C" for item in focus_items[:4])
            )
        return {
            "segments": segments,
            "compact_text": " | ".join(f"{item['label']} {item['value']}" for item in segments),
            "hover_lines": hover_lines,
        }

    def build_snapshot(self) -> dict[str, Any]:
        interval_ms = int(self.config.get("poll_interval_ms", 1000))
        cpu = self.sample_cpu()
        memory = self.sample_memory()
        gpu = sample_gpu()
        thermal = sample_thermal()
        storage = sample_storage(list(self.config.get("storage_watch", ["/", str(Path.home())])))
        network = self.sample_network(interval_ms)
        processes = sample_processes(max_items=8)
        services = sample_services(list(self.config.get("services_watch", [])))
        custom = sample_custom(list(self.config.get("custom_cards", [])))
        snapshot = {
            "timestamp": int(time.time()),
            "cpu": cpu,
            "memory": memory,
            "gpu": gpu,
            "thermal": thermal,
            "storage": storage,
            "network": network,
            "processes": processes,
            "services": services,
            "custom": custom,
            "config": {
                "default_tab": self.config.get("panel", {}).get("default_tab", "overview"),
                "enabled_tabs": self.config.get("panel", {}).get("enabled_tabs", []),
                "hover_enabled": bool(self.config.get("hover", {}).get("enabled", True)),
            },
        }
        snapshot["summary"] = self.build_summary(snapshot)
        return snapshot


def trim_history(path: Path, keep: int) -> None:
    if not path.exists():
        return
    lines = path.read_text().splitlines()
    if len(lines) <= keep:
        return
    write_atomic(path, "\n".join(lines[-keep:]) + "\n")


def write_snapshot(snapshot: dict[str, Any]) -> None:
    RUNTIME_DIR.mkdir(parents=True, exist_ok=True)
    write_atomic(RUNTIME_DIR / "snapshot.json", json.dumps(snapshot, ensure_ascii=True, indent=2))
    write_atomic(RUNTIME_DIR / "summary.txt", snapshot["summary"]["compact_text"] + "\n")
    history_path = RUNTIME_DIR / "history.jsonl"
    with history_path.open("a", encoding="utf-8") as handle:
        handle.write(json.dumps(snapshot, ensure_ascii=True) + "\n")
    trim_history(history_path, DEFAULT_HISTORY_LIMIT)


def command_run(_args: argparse.Namespace) -> int:
    while True:
        config = load_config()
        sampler = Sampler(config)
        break

    interval_ms = int(config.get("poll_interval_ms", 1000))
    while True:
        config = load_config()
        sampler.config = config
        snapshot = sampler.build_snapshot()
        if "config_error" in config:
            snapshot["config_error"] = config["config_error"]
        write_snapshot(snapshot)
        interval_ms = int(config.get("poll_interval_ms", 1000))
        time.sleep(max(interval_ms, 200) / 1000.0)


def load_or_sample() -> dict[str, Any]:
    snapshot_path = RUNTIME_DIR / "snapshot.json"
    if snapshot_path.exists():
        try:
            return json.loads(snapshot_path.read_text())
        except Exception:
            pass
    sampler = Sampler(load_config())
    snapshot = sampler.build_snapshot()
    write_snapshot(snapshot)
    return snapshot


def command_snapshot(args: argparse.Namespace) -> int:
    snapshot = load_or_sample()
    if args.pretty:
        print(json.dumps(snapshot, ensure_ascii=True, indent=2))
    else:
        print(json.dumps(snapshot, ensure_ascii=True))
    return 0


def command_summary(_args: argparse.Namespace) -> int:
    snapshot = load_or_sample()
    print(snapshot.get("summary", {}).get("compact_text", ""))
    return 0


def command_sample(_args: argparse.Namespace) -> int:
    sampler = Sampler(load_config())
    snapshot = sampler.build_snapshot()
    write_snapshot(snapshot)
    print(json.dumps(snapshot, ensure_ascii=True, indent=2))
    return 0


def build_parser() -> argparse.ArgumentParser:
    parser = argparse.ArgumentParser(prog="syspaneld")
    subparsers = parser.add_subparsers(dest="command", required=True)

    run_parser = subparsers.add_parser("run", help="Run the sampler daemon loop")
    run_parser.set_defaults(func=command_run)

    sample_parser = subparsers.add_parser("sample", help="Sample once and write runtime files")
    sample_parser.set_defaults(func=command_sample)

    snapshot_parser = subparsers.add_parser("snapshot", help="Print the current snapshot JSON")
    snapshot_parser.add_argument("--pretty", action="store_true")
    snapshot_parser.set_defaults(func=command_snapshot)

    summary_parser = subparsers.add_parser("summary", help="Print compact summary text")
    summary_parser.set_defaults(func=command_summary)
    return parser


def main() -> int:
    parser = build_parser()
    args = parser.parse_args()
    return int(args.func(args))


if __name__ == "__main__":
    sys.exit(main())
