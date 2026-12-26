extends "res://scripts/campaign/residential_mesh.gd"
## Dress the existing vertical CFL fittings. The separate wall sconces
## have horizontal sockets; neither their envelope nor their aim changes.
const RIM=Color("876037")
const STRAP=Color("4d4235")
const OPAL=Color("f1e5cf")
const EDGE=Color("c6b197")
const FLUTES=16
const SEGMENTS=FLUTES*6

static func fit(holder: Node3D,layer: int,row: Dictionary,entry: Dictionary,cache: Dictionary):
	var id=str(entry.mesh.get_meta("source_node",entry.mesh.name))
	var cage=id in ["Focus_01","Focus_01_002","Focus_01_001"]
	if not cage and not id.begins_with("Focus_02"): return
	if not cache.has(cage):
		var blank=new()
		blank.rose(cage)
		if cage: blank.guard()
		else: blank.halo()
		cache[cage]=blank.bake()
	var shell=MeshInstance3D.new()
	shell.mesh=cache[cage]; shell.layers=layer
	shell.name=("Guard_" if cage else "Lantern_")+id
	shell.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	shell.visibility_range_end=25.
	holder.add_child(shell)
	shell.position=entry.box.get_center(); shell.position.y=entry.box.end.y
	if not cage:
		# Share the housing, never the switch state, across rooms.
		if not row.has("diffuser"):
			var opal=shell.mesh.surface_get_material(1).duplicate()
			opal.emission_enabled=true; opal.emission=Color("ffddb3")
			# Unlike the imported CFL there is no painted emission mask
			# on the pressed glass. Multiplying by it made the bowl black.
			opal.emission_operator=BaseMaterial3D.EMISSION_OP_ADD
			opal.emission_energy_multiplier=0.
			row.materials.append(opal)
			row.diffuser=opal
		shell.set_surface_override_material(1,row.diffuser)

func rose(cage: bool):
	turn(Vector3.ZERO,[Vector2(.081,-.078),Vector2(.095,-.064),Vector2(.114,-.06),
		Vector2(.119,-.052),Vector2(.138,-.046),Vector2(.142,-.035),Vector2(.14,.004)],STRAP,METAL,32)
	turn(Vector3.ZERO,[Vector2(.112,-.058),Vector2(.121,-.056),Vector2(.125,-.049),
		Vector2(.139,-.044),Vector2(.14,-.04)],RIM,METAL,32)
	for j in 3:
		var a=j*TAU/3.
		var p=Vector3(.109*cos(a),-.062,.109*sin(a))
		rod(p+Vector3.DOWN*.005,p+Vector3.UP*.008,.007,BRASS)
	if cage: return
	turn(Vector3.ZERO,[Vector2(.109,-.115),Vector2(.117,-.108),Vector2(.115,-.104),
		Vector2(.092,-.088),Vector2(.091,-.068)],RIM,METAL,32)
	turn(Vector3.ZERO,[Vector2(0,-.344),Vector2(.019,-.337),Vector2(.022,-.322),
		Vector2(.05,-.317),Vector2(.056,-.31),Vector2(.054,-.299),Vector2(0,-.296)],RIM,METAL,32)

func halo():
	# Radial pleats terminate at a drawn brass band. Derive smooth
	# normals from both tangents so the ridges catch moving light.
	var profile=[
		Vector3(.021,-.312,0),Vector3(.051,-.309,.001),Vector3(.093,-.305,.005),
		Vector3(.161,-.286,.007),Vector3(.205,-.263,.01),Vector3(.235,-.231,.009),
		Vector3(.242,-.204,.004),Vector3(.241,-.188,.003),Vector3(.236,-.162,.006),
		Vector3(.204,-.141,.005),Vector3(.107,-.105,.002),Vector3(.069,-.097,0)]
	use(GLAZE)
	var start=count
	for i in profile.size():
		var p=profile[i]
		var slope=profile[mini(i+1,profile.size()-1)]-profile[maxi(i-1,0)]
		for j in SEGMENTS:
			var a=TAU*j/SEGMENTS
			var d=Vector3(cos(a),0,sin(a))
			var c=cos(a*FLUTES)
			var r=p.x+c*p.z
			var across=Vector3(-d.z,0,d.x)*r-d*(sin(a*FLUTES)*FLUTES*p.z)
			var along=d*(slope.x+c*slope.z)+Vector3.UP*slope.y
			point(d*r+Vector3.UP*p.y,along.cross(across).normalized(),EDGE.lerp(OPAL,.78+.22*c))
		if i: join(start+SEGMENTS*(i-1),SEGMENTS)
	turn(Vector3.ZERO,[Vector2(.233,-.205),Vector2(.247,-.201),Vector2(.248,-.196),
		Vector2(.247,-.189),Vector2(.235,-.186)],RIM,METAL,64)
	turn(Vector3.ZERO,[Vector2(.246,-.197),Vector2(.25,-.196),Vector2(.249,-.193)],BRASS,METAL,64)

func guard():
	for y in [-.265,-.189,-.089]:
		turn(Vector3.ZERO,[Vector2(.086,y-.006),Vector2(.092,y-.005),
			Vector2(.093,y+.005),Vector2(.086,y+.006),Vector2(.086,y-.006)],RIM,METAL)
	for i in 10:
		var a=TAU*i/10
		var d=Vector3(cos(a),0,sin(a))
		tube([d*.101+Vector3.DOWN*.057,d*.09+Vector3.DOWN*.09,
			d*.09+Vector3.DOWN*.263,d*.077+Vector3.DOWN*.287,d*.017+Vector3.DOWN*.311],.004,STRAP)
	rod(Vector3.DOWN*.322,Vector3.DOWN*.303,.021,RIM)
