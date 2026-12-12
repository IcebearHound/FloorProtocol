# Changelog

## 1.0.1 - 2026-09-10

- Rebuilt the customer ZIP with a single clean versioned root directory.
- Refined the buyer-facing README with clearer installation, demo, package-structure, compatibility, and update guidance.
- Added a dedicated `AI_DISCLOSURE.txt`.
- Added `SHA256SUMS.txt` for package integrity checks.
- Updated package version metadata to `1.0.1`.
- Clarified that the published Version 1 compatibility and benchmark data comes from the unchanged `1.0.0` runtime.
- Revalidated static runtime dependencies and ZIP integrity.
- No Version 1 effect, shader, preset, scene, or runtime API changes.

## 1.0.0 — 2026-09-01

First stable release.

### Included

- VHS / analog signal effect with three presets
- PSX pixelation and color-reduction effect with three presets
- CRT display effect, three presets, and interruptible power transition
- Security-camera effect, three presets, customizable HUD, and signal-loss burst
- Shared effect-stack controller
- Responsive interactive playground
- Low, Medium, and High quality modes
- Installation, API, effect, and performance documentation

### Verification

- Runtime parameter clamping and effect-specific preset validation
- Small-window, 4:3, 16:9, and ultrawide layout checks
- Interrupted-animation recovery tests
- Multi-effect stacking and all 24 four-effect orderings
- Clean consumer-project and extracted-ZIP installation tests
- Compatibility and Forward+ renderer validation
- Godot 4.2.2–4.7.1 compatibility matrix
