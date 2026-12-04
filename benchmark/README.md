# Remya Screen Capture Benchmarks

Reproducible memory-retention benchmarks for the resident `remya_screen_capture --background` process.

## `overlay_retention.py`

Measures `Pss`, `Pss_Anon`, `Rss`, `VmHWM`, and thread count of the live resident `remya_screen_capture --background` process before, during, and after repeated overlay open/close cycles on Hyprland.

### Examples

Measure 3 consecutive color-picker open/close cycles:

```bash
python benchmark/overlay_retention.py --mode color --cycles 3
```

Measure region overlay cycles and emit JSON:

```bash
python benchmark/overlay_retention.py --mode region --cycles 3 --json
```
