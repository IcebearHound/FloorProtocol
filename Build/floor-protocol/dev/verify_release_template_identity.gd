class_name FloorReleaseIdentityProbe
extends SceneTree

func _initialize():
	if not OS.has_feature("template_release"):
		push_error("The selected engine is not a release export template.")
		quit(1)
		return
	print("RELEASE_TEMPLATE_IDENTITY template_release=true")
	quit()
