extends Node3D
## The second night: one more set of steps than there are people downstairs.
## Walk in counterpoint and keep going after the player stops. Reuse the
## footprint that turns up on the real stairs on D4.
const Residue=preload("res://scripts/campaign/water_stair.gd")
const LAYER=1<<16
const PLASTER=3.593
const COUNT=8
var marks: Array[MeshInstance3D]=[]
var born=PackedFloat32Array()
var drop: MeshInstance3D
var foot=0
var previous: Vector3
var contact=-1
var answer=INF
var still=0.
var rush=false
var next=.27
var taps=0

enum {OUTSIDE,FOYER,KITCHEN,GARAGE}
static func entrance(feet: Vector3) -> int:
	if feet.y<.30 or feet.y>.81 or feet.x>5.52: return OUTSIDE
	if feet.x> -2.12 and feet.z>1.91 and feet.z<4.95: return FOYER
	if feet.x>1.13 and feet.z> -6.48 and feet.z<=1.91: return KITCHEN
	if feet.x> -1.79 and feet.x<=1.13 and feet.z> -2.14 and feet.z<-.58: return GARAGE
	return OUTSIDE

func stamp(shape: Mesh,mat: Material) -> MeshInstance3D:
	var part=MeshInstance3D.new()
	part.mesh=shape; part.material_override=mat
	part.layers=LAYER
	part.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	part.gi_mode=GeometryInstance3D.GI_MODE_DISABLED
	part.set_meta("optical_only",true)
	part.hide()
	add_child(part)
	return part

func start(house: Node3D,p,room: int=FOYER):
	name="OneMoreStep"
	global_transform=house.global_transform
	previous=p.global_position
	var footprint=QuadMesh.new()
	footprint.size=Vector2(.222,.31)
	# Each path ends above the entry just used. The shortest way from
	# the alley cuts through the garage, behind the open stairwell.
	var origin=Vector3(2.86,PLASTER,2.39)
	var toward=Vector3(-.916,0,.401)
	if room==KITCHEN:
		origin=Vector3(1.61,PLASTER,-1.29)
		toward=Vector3(.31,0,-.951)
	elif room==GARAGE:
		origin=Vector3(3.12,PLASTER,-1.17)
		toward=Vector3(-.997,0,-.08)
	toward=toward.normalized()
	var across=toward.cross(Vector3.DOWN)
	for i in COUNT:
		var side=1. if i%2 else -1.
		var ink=Residue.residue(0)
		ink.set_shader_parameter("overhead",true)
		ink.set_shader_parameter("toe",side)
		ink.set_shader_parameter("footfall",.035)
		var mark=stamp(footprint,ink)
		var offset=origin+toward*(i*.674)+across*side*.118
		mark.transform=Transform3D(Basis(across,toward,Vector3.DOWN).rotated(Vector3.UP,.136*side),offset)
		marks.append(mark)
	var bead=SphereMesh.new()
	bead.radius=.007; bead.height=.022; bead.radial_segments=9; bead.rings=5
	var slip=StandardMaterial3D.new()
	slip.albedo_color=Color("3c585f"); slip.roughness=.11
	slip.emission_enabled=true; slip.emission=Color("899e9f")
	drop=stamp(bead,slip)

func advance(p,age: float,dt: float) -> bool:
	var travel=p.global_position-previous
	previous=p.global_position
	if travel.length_squared()>4. or previous.distance_squared_to(marks[-1].global_position)>86.: return true
	var floor_y=to_local(previous).y
	still=still+dt if Vector2(travel.x,travel.z).length()<dt*.21 else 0.
	if foot<COUNT:
		# After two steps of its own it answers the actual shoe, even if the
		# player crouches or sprints. Pushing against a wall makes no contact.
		if foot>=2 and p.soles.contacts!=contact: answer=age+.125
		contact=p.soles.contacts
		if (foot>=2 and (still>.83 or floor_y>1.)) or age>4.8: rush=true
		if age>=next and (foot<2 or age>=answer or rush):
			var mark=marks[foot]
			born.append(age); mark.show()
			p.game.sound.spatial("step_wet",mark.global_position,-17.+foot*.88)
			foot+=1
			next=age+(.48 if foot==COUNT else .17 if rush else .43 if foot<2 else .226)
			answer=INF
	elif taps<2 and age>=next:
		# The same patch of plaster is now under the player's feet. Leave
		# a gap while they climb; don't cut the sound off at the landing.
		var climbing=floor_y>1. and floor_y<3.65 and age-born[-1]<2.8
		if taps>0 or not climbing:
			p.game.sound.spatial("rain_tap",marks[-1].global_position,-10.-3.*taps)
			taps+=1
			next=age+.285
	var torch=foot>0 and p.effective_flashlight()
	for i in foot:
		var ink=marks[i].material_override
		var beam=0.
		if torch:
			var ray=p.camera.global_position.direction_to(marks[i].global_position)
			beam=smoothstep(.84,.985,-p.camera.global_basis.z.dot(ray))
		ink.set_shader_parameter("age",age-born[i])
		ink.set_shader_parameter("beam",beam)
	if foot==COUNT:
		var t=age-next
		if taps==2 and t>=0. and t<.79:
			drop.show()
			drop.position=marks[-1].position-Vector3.UP*(.014+4.91*t*t)
			drop.scale.y=1.+2.8*t
		elif drop.visible:
			p.game.sound.spatial("bed_drip",marks[-1].global_position-Vector3.UP*3.1,-13.)
			drop.hide()
		return age-born[-1]>6.35
	return false
