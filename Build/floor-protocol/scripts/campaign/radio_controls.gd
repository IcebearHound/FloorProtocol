extends "res://scripts/campaign/residential_mesh.gd"
## Millimetres in the source receiver's own mesh frame. The red programme
## scale is printed on the supplied front; the moving brass needle only
## reads the secondary pickup. Neither moves the official frequency.
const AXIS=Basis(Vector3.RIGHT,PI*.5)
const BAKELITE=Color("191819")
const SILVER=Color("d6ccba")
const HANDLE=Vector3(77.3,57.5,35.)
const TRAVEL=48.8
static var parts={}

func spindle(at: Vector3,r: float,h: float,stop: bool=false):
	turn(at,[Vector2(r+1.8,0.),Vector2(r+1.8,.5),Vector2(r+1.3,1.25),
		Vector2(r-.4,1.25)],Color("9b917f"),METAL,48,AXIS)
	turn(at,[Vector2(r-.4,0),Vector2(r,1.6),Vector2(r,h-1.8),
		Vector2(r-1.,h),Vector2(0,h)],BAKELITE,PAINT,48,AXIS)
	var grip=40 if r>11 else 32
	for i in grip:
		var rotation=Basis(Vector3.BACK,i*TAU/grip)
		box(at+rotation*Vector3(0,r,h*.51),Vector3(r*PI/grip,.95,h*.61),Color("373434"),PAINT,rotation)
	if stop:
		var axis=Basis(Vector3.BACK,-.81)
		box(at+Vector3(0,0,h+1.),Vector3(5.,2.*r-1,2.6),INK,PAINT,axis)
		box(at+axis*Vector3(0,.57*r,h+2.4),Vector3(1.3,5,.3),IVORY,PAINT,axis)
		return
	var face=r*.78
	turn(at,[Vector2(face+.9,h-.1),Vector2(face+.2,h+.72),Vector2(0,h+1.32)],SILVER,METAL,48,AXIS)
	turn(at,[Vector2(face,h+.76),Vector2(face-.6,h+.80)],BRASS,METAL,48,AXIS)
	box(at+Vector3(0,r*.79,h+.98),Vector3(1.7,r*.48,.55),Color("df823e"),PAINT)
	# The black slot in the orange inlay is easy to follow while turning.
	box(at+Vector3(0,r*.79,h+1.3),Vector3(.53,r*.35,.13),BAKELITE,PAINT)

func fixed():
	spindle(Vector3(77.,92.6,35.),10.,7.5,true)
	spindle(Vector3(78.,23.5,35.),9.8,8.)
	for x in [14.65,51.2]:
		box(Vector3(x,57.8,35.45),Vector3(1.25,55.8,1.2),SILVER,METAL)
	for y in [30.6,85.]:
		box(Vector3(32.93,y,35.45),Vector3(37.8,1.3,1.15),SILVER,METAL)
	for x in [-99.,98.9]:
		for y in [3.7,111.7]:
			var at=Vector3(x,y,35.05)
			turn(at,[Vector2(1.5,0),Vector2(1.35,.5),Vector2(0,.72)],Color("93887c"),METAL,16,AXIS)
			box(at+Vector3(0,0,.78),Vector3(1.95,.45,.22),BAKELITE,PAINT,Basis(Vector3.BACK,.4 if x>0 else -.94))

func needle():
	box(Vector3(32.9,57.8,36.1),Vector3(34.2,1.3,.46),BRASS,PAINT)
	box(Vector3(32.9,58.2,36.4),Vector3(33.9,.7,.28),IVORY,GLAZE)
	for x in [16.,49.8]:
		box(Vector3(x,57.8,36.45),Vector3(2.1,3.15,1.),BRASS,METAL)

static func make(parent: Node3D,id: String,at: Vector3) -> MeshInstance3D:
	var n=MeshInstance3D.new()
	n.name=id; n.mesh=parts[id]; n.position=at
	n.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(n)
	return n

static func fit(radio: Node3D,live: bool=false) -> Node3D:
	var source=radio.find_child("IndexedModel",true,false)
	if source.has_node("Dials"): return source.get_node("Dials")
	if not parts.has("Rim"):
		var factory=load("res://scripts/campaign/radio_controls.gd")
		var part=factory.new(); part.fixed(); parts.Rim=part.bake()
		part=factory.new(); part.spindle(Vector3.ZERO,13.6,11.); parts.Tuning=part.bake()
		part=factory.new(); part.needle(); parts.Line=part.bake()
	var face=Node3D.new()
	face.name="Dials"; face.scale=Vector3.ONE*.001; source.add_child(face)
	make(face,"Rim",Vector3.ZERO)
	make(face,"Tuning",HANDLE)
	if live: make(face,"Line",Vector3.ZERO).hide()
	return face

# Only the instance in the bag or the player's hands has a stowed antenna.
static func fold(holder: Node3D):
	var body=holder.find_child("IndexedModel",true,false) as MeshInstance3D
	if not parts.has("Packed"):
		var arrays=body.mesh.surface_get_arrays(0)
		var points: PackedVector3Array=arrays[Mesh.ARRAY_VERTEX]
		for i in points.size():
			if points[i].y>.14: points[i].y=.14+(points[i].y-.14)*.055
		arrays[Mesh.ARRAY_VERTEX]=points
		var folded=ArrayMesh.new()
		folded.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,arrays)
		parts.Packed=folded
	body.mesh=parts.Packed
