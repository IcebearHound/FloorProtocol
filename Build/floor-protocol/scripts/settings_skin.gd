extends RefCounted
## Shared with the main menu; settings no longer introduce a second palette.
const Bloodlines=preload("res://scripts/registry_skin.gd")
static func build(base: Theme) -> Theme:
	return base
static func panel() -> StyleBox:
	return Bloodlines.box("panel")
