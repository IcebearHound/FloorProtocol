# Testing and Performance

## Release verification

The Version 1 runtime was verified before the original 1.0.0 packaging with the checks below. Version 1.0.1 contains no runtime changes:

- A headless full-demo parse and startup smoke test
- Component layout checks at 16:9, 4:3, ultrawide, and small viewport sizes
- Installation into a separate clean consumer project
- Extraction and execution from the completed customer ZIP
- Effect-specific preset rejection and runtime parameter-bound checks
- Interrupted CRT and CCTV animation recovery checks
- Four-effect stacking, reordering, and global bypass checks
- Explicit per-layer back-buffer validation and live stacked-effect rendering

The development test harness is intentionally not part of the customer
download. The packaged demo and reusable add-on contain no test scripts, logs,
build tools, or generated test artifacts.

## Verified engine versions

- Godot 4.2.2 stable
- Godot 4.3 stable
- Godot 4.4.1 stable
- Godot 4.5.1 stable
- Godot 4.6.3 stable
- Godot 4.7.1 stable

For every listed version, the extracted customer add-on passed API, preset,
viewport, animation, controller, and stack-order checks. Every preset/quality
combination and all 24 four-effect stack orders also produced valid frames in
both Compatibility/OpenGL and Forward+/Vulkan.

## Verified environment and coverage limits

- Windows 11
- NVIDIA GeForce RTX 3050 6 GB Laptop GPU
- Compatibility renderer with OpenGL 3.3
- Forward+ renderer with Vulkan 1.4.341
- 640×360, 1280×720, 1920×1080, 1024×768, 2560×1080,
  2560×1440, and 3440×1440 test sizes

Godot 4.0 and 4.1 are not supported. Linux, macOS, mobile, web, AMD, Intel, and
integrated graphics were not included in the current verification matrix.

## Profiling guidance

The demo reports its current frame rate and approximate frame time. Those values
measure the entire demo, not only the shader, and vary by hardware, drivers,
renderer, resolution, and frame-rate limits.

For a real project:

1. Profile the game with the effect disabled.
2. Enable one effect at a time.
3. Test the target display resolution and weakest supported hardware.
4. Lower the quality mode before reducing the game's internal resolution.

The CRT Low mode removes the extra color-channel and softening samples while
preserving curvature, scanlines, the phosphor mask, flicker, and power animation.

The toolkit does not promise a universal frame rate. It provides quality modes
and bypass controls so developers can make an informed tradeoff.

Raw measurements and methodology are recorded in `benchmark-results.md`.
