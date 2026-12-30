extends "res://scripts/campaign/parked_saloons.gd"
## The same pressed body and fogged windows as the abandoned cars below,
## but no contact decal, collision or fixed wheels. One casting per stage.
const Meshwork=preload("res://scripts/campaign/residential_mesh.gd")
const FINISH=[Color("e9aa32"),Color("d89b2c"),Color("e1a032")]

func coachwork() -> ArrayMesh:
	shell()
	cabin()
	for s in [-1,1]:
		# Doors, rain gutter, grille, wipers. Keep these in the shell's
		# existing surfaces; no independent mesh for each chrome strip.
		for ends in [[-.896,-.986],[-.198,-.18],[.733,.835]]:
			rod(Vector3(.808*s,.216,ends[0]),Vector3(.811*s,.663,ends[1]),.0042,BLACK,CLOTH,5)
		for z in [-.802,-.015]:
			box(Vector3(.815*s,.63,z),Vector3(.027,.052,.162),BLACK,CLOTH)
			rod(Vector3(.836*s,.641,z-.071),Vector3(.836*s,.641,z+.071),.013,CHROME,METAL,8)
		rod(Vector3(.766*s,.775,-1.316),Vector3(.766*s,.775,.925),.007,CHROME,METAL,8)
		var blade=Vector3(.259*s,.874-.046*s,.867+.064*s)
		rod(Vector3(.454*s,.78,.984),blade,.009,BLACK,CLOTH,6)
		rod(blade-Vector3.RIGHT*.224,blade+Vector3.RIGHT*.224,.013,BLACK,CLOTH,6)
		for j in 10:
			box(Vector3(s*(.315+.031*j),.536,2.139),Vector3(.006,.127,.007),Color("b7a686"),METAL)
		for j in 4:
			box(Vector3(s*(.322+.084*j),.582,-2.143),Vector3(.008,.126,.006),Color("712724"),GLAZE)
		for end in [-1,1]:
			box(Vector3(.19*s,.286,2.16*end),Vector3(.012,.014,.009),CHROME,METAL)
	conduits()
	for j in 5:
		box(Vector3(0,.472+j*.032,2.139),Vector3(.476,.009,.013),CHROME,METAL)
	return bake()

func conduits():
	for s in [-1,1]:
		# Hose fittings actually pass through the turned window seal.
		turn(Vector3(s*.714,.869,.387),[Vector2(.095,-.041),Vector2(.099,.016),
			Vector2(.086,.018),Vector2(.078,.027),Vector2(.064,.027)],Color("918274"),METAL,16,
			Basis(Vector3.BACK,-1.207*s))
		for i in 5:
			var offset=Vector3(.04,0.,0.).rotated(Vector3.UP,i*TAU/5.)
			var run=PackedVector3Array()
			for j in 13:
				var t=j/12.
				var center=Vector3(s*(.667+.155*sin(t*PI*.92)),.79+.507*t,.375+t*.022)
				run.append(center+offset.rotated(Vector3.UP,t*5.8))
			sweep(run,.027,Color("251d1a") if i%2==0 else Color("4b2820"),GLAZE,6)

# One finish on a moving part. The highlights travel with the stamped
# slots and bolts; the left/right orientation is set on the static pivot.
static func wheel() -> ArrayMesh:
	var b=Meshwork.new()
	b.turn(Vector3.ZERO,[Vector2(.147,-.093),Vector2(.232,-.088),Vector2(.264,-.061),
		Vector2(.264,.061),Vector2(.247,.089),Vector2(.215,.099),Vector2(.157,.096)],TYRE,METAL,24,SIDE)
	b.turn(Vector3.ZERO,[Vector2(.165,.084),Vector2(.172,.103),Vector2(.149,.106),
		Vector2(.135,.084),Vector2(.058,.096),Vector2(.043,.112),Vector2(0.,.112)],Color("ada89c"),METAL,20,SIDE)
	for j in 8:
		var rot=Basis(Vector3.RIGHT,TAU*j/8.)
		b.box(rot*Vector3(.093,.111,0.),Vector3(.013,.055,.042),BLACK,METAL,rot)
		if j%2==0:
			b.rod(rot*Vector3(.097,.059,0.),rot*Vector3(.119,.059,0.),.011,CHROME,METAL,6)
	var mesh=b.bake()
	var finish=mesh.surface_get_material(0) as StandardMaterial3D
	finish.metallic=.26
	finish.roughness=.6
	return mesh

static func lenses() -> ArrayMesh:
	var b=Meshwork.new()
	for s in [-1,1]:
		b.box(Vector3(.458*s,.536,2.133),Vector3(.314,.126,.006),Color.WHITE)
		b.box(Vector3(.477*s,.584,-2.137),Vector3(.328,.105,.008),Color("ef230b"))
	var mesh=b.bake()
	var glass=mesh.surface_get_material(0) as StandardMaterial3D
	glass.shading_mode=BaseMaterial3D.SHADING_MODE_UNSHADED
	return mesh

static func part(parent: Node3D,mesh: ArrayMesh,key: String) -> MeshInstance3D:
	var n=MeshInstance3D.new()
	n.name=key
	n.mesh=mesh
	n.gi_mode=GeometryInstance3D.GI_MODE_DISABLED
	n.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	n.set_meta("optical_only",true)
	parent.add_child(n)
	return n

func assemble(hull: Node3D,body: ArrayMesh,tyre: ArrayMesh,glass: ArrayMesh,slot: int) -> Array:
	var car=part(hull,body,"Saloon")
	var enamel=body.surface_get_material(0).duplicate()
	enamel.set_shader_parameter("finish",FINISH[slot])
	car.set_surface_override_material(0,enamel)
	var wheels=[]
	for s in [-1,1]:
		for z in [REAR,FRONT]:
			var hub=Node3D.new()
			hull.add_child(hub)
			hub.position=Vector3(.69*s,.264,z)
			if s<0: hub.rotation.y=PI
			wheels.append(part(hub,tyre,"Wheel"))
	part(hull,glass,"Lamps")
	return wheels
