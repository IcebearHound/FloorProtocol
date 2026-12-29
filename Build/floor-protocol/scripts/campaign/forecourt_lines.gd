extends "res://scripts/campaign/residential_mesh.gd"
## A single painted surface on the asphalt. Never paint across the shop's
## raised kerb, either island, or the opening in the back of the service lane.
const Sheet=preload("res://scripts/campaign/forecourt_shift.gd")
const WASH=Color("eee3c8")
const YELLOW=Color("f4b13d")
const BLUE=Color("446caf")

func surface(finish: int) -> StandardMaterial3D:
	var mat=super.surface(finish)
	mat.albedo_texture=preload("res://assets/forecourt/concrete.png")
	mat.albedo_color=Color(1.93,1.88,1.78)
	mat.uv1_triplanar=true
	mat.uv1_scale=Vector3.ONE*.91
	mat.roughness=.85; mat.metallic_specular=.12
	mat.texture_filter=BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	return mat

func stripe(a: Vector2,b: Vector2,width: float,ink: Color,level:=.012):
	var edge=(b-a).normalized().orthogonal()*(width*.5)
	var first=count
	for p in [a-edge,a+edge,b+edge,b-edge]:
		point(Vector3(p.x,level,p.y),Vector3.UP,ink)
	tri(first,first+1,first+2); tri(first,first+2,first+3)

func arrow(at: Vector2,heading: Vector2,scale_by: float,ink: Color):
	var along=heading*scale_by
	var side=along.orthogonal()*.4
	stripe(at-along,at+along*.31,.17*scale_by,ink)
	for sense in [-1,1]:
		stripe(at+side*sense,at+along*.42,.17*scale_by,ink)

func paint():
	use(PAINT)
	# The dual pump lanes and their worn, interrupted stop lines.
	for x in [Sheet.ISLAND_01,Sheet.ISLAND_02]:
		for side in [-1,1]:
			var inner=x+side*1.36
			var outer=x+side*4.63
			for i in 6:
				var z=26.6+i*2.49
				stripe(Vector2(outer,z),Vector2(outer,z+1.21),.094,WASH)
			for z in [26.25,41.3]:
				stripe(Vector2(inner,z),Vector2(outer,z),.117,WASH)
			for i in 4:
				var z=28.42+i*3.39
				stripe(Vector2(inner,z),Vector2(inner,z+1.86),.07,YELLOW)
			arrow(Vector2(x+side*3.,43.6),Vector2.UP,1.28,WASH)
	# A short pedestrian route from the motor pool to the public walk.
	var bike=Vector2(Sheet.PARK.x,Sheet.PARK.z)
	for side in [-1,1]:
		var edge=bike+Vector2(side*2.28,2.24)
		stripe(edge,edge-Vector2(0,4.51),.126,BLUE)
		stripe(edge,bike+Vector2(0,2.24),.126,BLUE)
		stripe(bike+Vector2(1.8*side,-2.27),bike+Vector2(2.34*side,-2.27),.126,BLUE)
	for i in 7:
		var z=14.25+i*.66
		stripe(Vector2(-107.,z),Vector2(-105.46,z),.232,WASH)
	for i in 6:
		var x=-108.-i*.61
		stripe(Vector2(x,18.96),Vector2(x,19.78),.112,WASH)
	for i in 5:
		var x=-114.-i*1.08
		stripe(Vector2(x,16.98),Vector2(x-.54,17.52),.122,YELLOW)
	# A three-sided white return cradle, repeated narrow wheel marks,
	# then opposed corners around the original position of the trolley.
	var dock=Vector2(Sheet.DOCK.x,Sheet.DOCK.z)
	var start=Vector2(Sheet.CART.x,Sheet.CART.z)
	stripe(dock-Vector2(.78,.65),dock+Vector2(.78,-.65),.138,WASH)
	for way in [-1,1]:
		var leg=Vector2(.707*way,0)
		stripe(dock+leg-Vector2(0,.6),dock+leg+Vector2(0,.78),.141,WASH)
		stripe(dock+leg+Vector2(0,.71),dock+leg*.48+Vector2(0,.71),.14,WASH)
		for j in 6:
			var from=dock+leg+Vector2(0,2.38+1.29*j)
			stripe(from,from+Vector2(0,.74),.07,WASH)
		for end in [-1,1]:
			var corner=start+leg+Vector2(0,end*.7)
			stripe(corner,corner-Vector2(0,end*.36),.107,YELLOW)
			stripe(corner,corner-leg*.59,.107,YELLOW)
	for j in 3:
		arrow(dock+Vector2(0,3.08+2.77*j),Vector2.UP,.72,WASH)
	# The driver's yellow hatch is outside the mesh; the fitter's narrow
	# escape stripe is at the opposite end, clear of the two steel rails.
	var stop=Vector2(Sheet.GATE.x,Sheet.GATE.z)
	for side in [-1,1]:
		var x=stop.x+1.36*side
		stripe(Vector2(x,Sheet.REAR+.16),Vector2(x,stop.y-.19),.099,YELLOW)
		stripe(stop+Vector2(0,1.06),stop+Vector2(2.*side,1.06),.14,YELLOW)
	for j in 9:
		var a=stop+Vector2(-1.75+j*.401,.21)
		stripe(a,a+Vector2(.338,.7),.159,YELLOW)
	arrow(Vector2(-101.,16.21),Vector2.UP,.69,WASH)
	arrow(stop+Vector2(0,2.56),Vector2.UP,.91,YELLOW)
