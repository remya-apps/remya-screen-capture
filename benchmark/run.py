#!/usr/bin/env python3
"""Measure region overlay startup in both modes and the resident mode's idle cost."""

from pathlib import Path
import sys

sys.path.insert(0, str(Path(__file__).resolve().parents[2] / "remya-core/tool/benchmark"))
from result import main
from startup import App, measure

APP = App(
    executable=Path.home() / ".local/bin/remya_screen_capture",
    unit="top.remya.screen_capture.gui.service",
    preference="remya-screen-capture.resident-startup",
    namespace="top.remya.screen_capture/overlay",
    open=("region",),
    close=("wtype", "-k", "Escape"),
    every_output=True,
)
LIMITS = {"on_demand": 1500, "resident": 1050, "memory": 130, "cpu": 1}
SUMMARY = (
    "The region overlay opens in {resident} ms with fast startup, which keeps {memory} MiB resident at "
    "{cpu}% of one CPU core while idle, or in {on_demand} ms on demand "
    "(median of 10 opens across {displays} displays, {machine})."
)

if __name__ == "__main__":
    raise SystemExit(main(APP.executable, lambda: measure(APP), LIMITS, SUMMARY))
