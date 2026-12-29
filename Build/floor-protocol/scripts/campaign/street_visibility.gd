extends RefCounted
## Distance policy for the fitted street, independent of the walking camera.
## A prepared district can receive fittings after the size budget; a fresh
## one can receive them before it. In both cases the assembly owns its range.
const MANAGED=&"street_visibility"

static func landmark(part: GeometryInstance3D):
	# Keep the silhouette in the depth buffer. Frustum, occluders, street
	# air and per-viewport mesh LOD still apply, including on surveillance.
	part.set_meta(MANAGED,true)
	part.visibility_range_end=0.
	part.visibility_range_end_margin=0.

static func assembly(root: Node3D):
	if root is GeometryInstance3D: landmark(root)
	for part in root.find_children("*","GeometryInstance3D",true,false):
		landmark(part)

static func mount(builder,parent: Node3D,key: String,layer: int=1) -> MeshInstance3D:
	var part=builder.mount(parent,key,layer,0.)
	landmark(part)
	return part

static func detail(part: GeometryInstance3D,reach: float):
	# Only expendable trim may recede. Forward+ blends the last fifth;
	# compatibility uses a smaller hysteresis band instead of alpha.
	var fade=RenderingServer.get_current_rendering_method()=="forward_plus"
	part.set_meta(MANAGED,true)
	part.visibility_range_end=reach
	part.visibility_range_end_margin=reach*(.2 if fade else .1)
	part.visibility_range_fade_mode=GeometryInstance3D.VISIBILITY_RANGE_FADE_SELF if fade else GeometryInstance3D.VISIBILITY_RANGE_FADE_DISABLED
