# Godot 4 Retro Horror FX Toolkit

A source-included retro-horror post-processing toolkit for Godot 4.2 and newer.

Version `1.0.1` is a packaging and documentation maintenance release. The Version 1 effects, shaders, presets, and runtime API are unchanged from `1.0.0`.

## What's included

- **VHS / Analog Signal** - noise, scanlines, tracking errors, color bleed, and vignette.
- **PSX / Color Reduction** - pixelation, reduced color levels, dithering, frame jitter, contrast, and saturation controls.
- **CRT / Curved Display** - curved glass, scanlines, RGB phosphor mask, flicker, color separation, and animated power transitions.
- **Security Camera / CCTV** - tint modes, digital noise, interference, lens distortion, zoom, configurable HUD, and signal-loss bursts.
- **12 ready-to-use presets** - three presets for each effect.
- **Three quality modes** - Low, Medium, and High.
- Runtime enable/disable and parameter controls.
- Multi-effect stacking and ordering through `RetroFXController`.
- Interactive demo project.
- Source-included GDScript, shaders, scenes, presets, and documentation.
- No third-party plug-ins or external textures required.

## Included presets

### VHS
- Clean Tape
- Worn Tape
- Lost Signal

### PSX
- Soft Signal
- Survival 1998
- Crushed Palette

### CRT
- Arcade Glass
- Security Monitor
- Dying Tube

### Security Camera
- Clean Feed
- Abandoned Facility
- Lost Signal

## Installation

No editor plug-in needs to be enabled.

1. Extract the ZIP.
2. Copy `addons/retro_horror_fx/` into your Godot project's `addons/` directory.
3. Open the project in Godot and allow the editor to import the new resources.
4. Instance one or more effect scenes from `res://addons/retro_horror_fx/components/`.
5. Apply a bundled preset or adjust the exported properties in the Inspector.

See `docs/getting-started.md` for code examples and controller usage.

## Try the demo

This download is also a standalone Godot demo project.

Open `project.godot` in Godot 4.2 or newer and run the project. The demo lets you compare all four effects, switch presets and quality modes, adjust parameters, trigger temporary effects, and stack multiple effects.

## Project structure

```text
addons/retro_horror_fx/      Runtime components, shaders, presets, and controller
demo/                        Interactive showcase project
docs/                        Getting started, API, effect references, testing, and benchmarks
CHANGELOG.md                 Release history
LICENSE.txt                  License terms
AI_DISCLOSURE.txt            AI-assisted production disclosure
VERSION.txt                  Package version
SHA256SUMS.txt               SHA-256 checksums for package files
project.godot                Standalone demo project
```

## Documentation

- `docs/getting-started.md` - installation and first integration
- `docs/api-reference.md` - runtime API and stack controller
- `docs/vhs-effect-reference.md` - VHS parameters and presets
- `docs/psx-effect-reference.md` - PSX parameters and presets
- `docs/crt-effect-reference.md` - CRT parameters, presets, and power transition
- `docs/security-camera-effect-reference.md` - CCTV parameters, presets, HUD, and signal loss
- `docs/testing-and-performance.md` - verification scope and profiling guidance
- `docs/benchmark-results.md` - measured benchmark results and methodology

## Compatibility

The toolkit targets Godot 4.2+ and supports both Compatibility/OpenGL and Forward+/Vulkan rendering.

The Version 1 runtime was validated during development with Godot 4.2.2, 4.3, 4.4.1, 4.5.1, 4.6.3, and 4.7.1 on Windows 11 with an NVIDIA GPU.

Linux, macOS, mobile, web, AMD, Intel, and integrated graphics were not part of that validation matrix. Profile the effects on your own target hardware before release.

See `docs/testing-and-performance.md` and `docs/benchmark-results.md` for details.

## License

You may use and modify the toolkit in personal and commercial end products under the included license. Attribution is appreciated but not required.

Do not redistribute the toolkit, modified toolkit source, or substantially equivalent extracted files as a standalone asset, library, template, starter kit, or competing product.

See `LICENSE.txt` for the full terms.

## AI-assisted production disclosure

Generative AI and AI-assisted coding tools were used during production. The package was assembled, reviewed, tested, documented, and prepared as an engine-ready toolkit.

See `AI_DISCLOSURE.txt` for details.

## Updating

When updating from an earlier release, replace the complete `addons/retro_horror_fx/` folder rather than mixing files from different versions.

Version `1.0.1` does not change the Version 1 effects, shaders, presets, or runtime API.
