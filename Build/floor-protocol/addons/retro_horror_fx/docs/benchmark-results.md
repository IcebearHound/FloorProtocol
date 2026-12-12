# Benchmark Results

## Test environment

- Toolkit version used for measurements: 1.0.0
- Version 1.0.1 contains no runtime changes, so these measurements remain the published Version 1 reference data.
- Godot: 4.7.1 stable
- GPU: NVIDIA GeForce RTX 3050 6GB Laptop GPU
- Compatibility driver: OpenGL 3.3
- Forward+ driver: Vulkan 1.4.341
- Quality: Medium
- Scene: bundled procedural corridor
- Method: 20 warm-up frames followed by 90 synchronized frames per case,
  vertical synchronization disabled

Values below are average total frame-loop time in milliseconds. They include
the small demo scene and engine scheduling, not only the shader. Sub-millisecond
differences can fall within normal scheduling variance, so use these results as
a compatibility and regression check rather than a universal performance
promise.

## Compatibility / OpenGL

| Resolution | Baseline | VHS | PSX | CRT | CCTV |
|---|---:|---:|---:|---:|---:|
| 1280×720 | 0.773 | 0.797 | 0.803 | 0.875 | 1.005 |
| 1920×1080 | 0.782 | 0.777 | 0.744 | 0.909 | 0.968 |
| 2560×1440 | 0.736 | 0.949 | 0.963 | 1.294 | 1.405 |
| 3440×1440 | 0.829 | 1.138 | 1.182 | 1.609 | 1.775 |

## Forward+ / Vulkan

| Resolution | Baseline | VHS | PSX | CRT | CCTV |
|---|---:|---:|---:|---:|---:|
| 1280×720 | 1.374 | 1.289 | 1.134 | 1.294 | 1.156 |
| 1920×1080 | 1.113 | 1.640 | 1.301 | 1.626 | 1.729 |
| 2560×1440 | 1.276 | 1.286 | 1.286 | 2.030 | 2.129 |
| 3440×1440 | 0.937 | 1.438 | 1.511 | 2.330 | 2.403 |

## Interpretation

All four effects compiled and rendered correctly in both tested renderers at
every resolution. CRT and CCTV are the most expensive effects because they use
additional screen samples and per-pixel display processing. Low quality removes
those extra samples when a target device needs more headroom.

Customers should profile their complete game on their weakest supported device;
these measurements do not represent mobile or integrated graphics hardware.
