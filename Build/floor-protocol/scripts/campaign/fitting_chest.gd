extends Node3D
## Zhou's folding work stand. Positive local Z faces into the garage.
## All four springs use the same mesh that will go into the player's hand.
const Space=preload("res://scripts/campaign/campaign_space.gd")
const Metal=preload("res://scripts/campaign/workshop_metal.gd")
const SCHEME=preload("res://assets/night_round/latch_etch.png")
const DECK=Vector3(-18.12,.972,-23.04)
const HINGE=Vector3(0,.060,-.144)
const FACE=Basis(Vector3.RIGHT,PI/2.)
const OPEN=-.57
const SHELL=Color("914334")
const RAIL=Color("c0b99f")
const BONE=Color("f1d9a0")
const SOOT=Color("232526")
var lid: Node3D
var parts: MultiMeshInstance3D
var work_light: OmniLight3D
var blocker: StaticBody3D
var opening=1.
var last=-INF

class Stock extends "res://scripts/campaign/route_objects.gd":
	func surface(finish: int) -> StandardMaterial3D:
		var m=super.surface(finish)
		if finish in [PAINT,METAL]:
			m.albedo_texture=Metal.ZINC if finish==METAL else Metal.ENAMEL
			m.uv1_triplanar=true
			m.uv1_scale=Vector3.ONE*1.7
			m.albedo_color=Color(2.12,2.06,1.9) if finish==METAL else Color(1.74,1.87,1.91)
			m.metallic=.61 if finish==METAL else .18
			m.roughness=.47 if finish==METAL else .59
		return m

	func fasten(at: Vector3):
		turn(at,[Vector2(.005,0),Vector2(.005,.002),Vector2(.003,.003),Vector2(0,.003)],RAIL,METAL,8,FACE)
		box(at+Vector3.BACK*.003,Vector3(.0068,.001,.0004),SOOT,PAINT,Basis(Vector3.BACK,.61))

	func stand(h: float):
		# The crossed steel legs and ferrules reach the actual slab.
		for side in [-1,1]:
			for s in [-1,1]:
				var x=(.155+.013*s)*side
				var sole=Vector3(x,-h+.018,s*.135)
				rod(sole,Vector3(x,-.115,-s*.116),.011,RAIL,METAL)
				soft(sole-Vector3.UP*.004,Vector3(.038,.028,.049),.009,SOOT)
				rod(sole,sole+Vector3(.0,.035,-s*.009),.0135,SOOT,PAINT)
				if side==1:
					rod(Vector3(-x,-h+.108,s*.105),Vector3(x,-h+.108,s*.105),.008,STEEL)
			var at=Vector3(side*.155,(-h-.097)*.5,.009)
			rod(at-Vector3.RIGHT*.034,at+Vector3.RIGHT*.034,.015,BRASS,METAL,8)
			for y in [-.18,-.234]:
				rod(Vector3(side*.167,y,.093),Vector3(side*.167,y-.019,.085),.012,SAFFRON,PAINT)
		rod(Vector3(-.154,-.125,.11),Vector3(.154,-.125,.11),.009,RAIL)
		soft(Vector3(0,-.134,0),Vector3(.423,.034,.268),.017,SOOT)

	func tray_body():
		soft(Vector3(0,-.073,0),Vector3(.47,.108,.301),.021,SHELL,PAINT,Basis.IDENTITY,.011)
		soft(Vector3(0,-.039,0),Vector3(.476,.009,.307),.021,RAIL,METAL)
		soft(Vector3(0,-.009,0),Vector3(.446,.018,.281),.01,SOOT,CLOTH)
		# Die-cut separator ribs. Each kit has a recessed pull ribbon.
		box(Vector3(0,.014,0),Vector3(.008,.028,.267),SOOT)
		box(Vector3(0,.014,0),Vector3(.421,.028,.008),SOOT)
		for side in [-1,1]:
			box(Vector3(0,.016,side*.143),Vector3(.455,.077,.014),SHELL)
			box(Vector3(side*.227,.016,0),Vector3(.015,.077,.288),SHELL)
			box(Vector3(side*.226,.053,0),Vector3(.016,.008,.298),RAIL,METAL)
			box(Vector3(0,.053,side*.144),Vector3(.451,.008,.012),RAIL,METAL)
			for z in [-.064,.064]:
				box(Vector3(side*.202,.008,z),Vector3(.028,.014,.045),SAFFRON,CLOTH)
				box(Vector3(side*.208,.014,z),Vector3(.013,.024,.046),SAFFRON,CLOTH)
				box(Vector3(side*.209,.021,z),Vector3(.01,.004,.042),SOOT)
			var at=Vector3(side*.174,.002,.155)
			soft(at,Vector3(.058,.009,.079),.009,RAIL,METAL,FACE)
			soft(at+Vector3(0,.011,.009),Vector3(.042,.009,.042),.006,STEEL,METAL,FACE)
			for sign_y in [-1,1]: fasten(at+Vector3(.019*sign_y,-.027,.005))
			rod(at+Vector3(-.022,-.012,.018),at+Vector3(.022,-.012,.018),.005,BRASS,METAL)
			rod(Vector3(side*.088,-.062,.142),Vector3(side*.088,-.062,.187),.008,STEEL)
			box(Vector3(side*.135,-.081,.151),Vector3(.042,.019,.003),BONE)
			rod(HINGE+Vector3(side*.125,0,0),HINGE+Vector3(side*.195,0,0),.01,STEEL)
		rod(Vector3(-.088,-.062,.187),Vector3(.088,-.062,.187),.009,STEEL)
		rod(Vector3(-.076,-.062,.187),Vector3(.076,-.062,.187),.015,SOOT,PAINT,14)
		for i in 17:
			var s=Vector3(-.072+i*.0088,-.062,.187)
			rod(s,s+Vector3.RIGHT*.003,.016,Color("423b36"),PAINT)

	func cover():
		soft(Vector3(0,.148,-.023),Vector3(.471,.032,.301),.019,SHELL,PAINT,FACE,.009)
		soft(Vector3(0,.151,-.006),Vector3(.437,.009,.266),.009,SOOT,PAINT,FACE)
		for side in [-1,1]:
			rod(Vector3(side*.035,0,0),Vector3(side*.125,0,0),.01,BRASS,METAL)
			box(Vector3(side*.173,.272,-.031),Vector3(.049,.028,.043),RAIL,METAL)
			for y in [.06,.242]:
				fasten(Vector3(.208*side,y,-.003))
			box(Vector3(.2*side,.165,-.041),Vector3(.01,.202,.01),RAIL,METAL)
		# Carrying side. The four strokes match the four filled cradles.
		for i in 4:
			box(Vector3((i-1.5)*.054,.152,-.0401),Vector3(.031,.073,.003),BONE,PAINT,Basis(Vector3.BACK,-.29))
		soft(Vector3(0,.019,.001),Vector3(.194,.012,.023),.006,RAIL,METAL,FACE)
		box(Vector3(0,.019,.007),Vector3(.172,.009,.003),BONE)

static func cradle(i: int) -> Transform3D:
	return Transform3D(FACE.inverse(),Vector3(-.1+(i%2)*.20,.016,-.064 if i<2 else .064))

func set_up(host: Node3D,at: Vector3):
	name="SpringService"
	host.add_child(self)
	position=at
	rotation.y=PI/2.
	var top=global_position
	var ray=PhysicsRayQueryParameters3D.create(top-Vector3.UP*.31,top-Vector3.UP*1.21,1)
	var floor_hit=get_world_3d().direct_space_state.intersect_ray(ray)
	var drop=top.y-floor_hit.position.y if not floor_hit.is_empty() else DECK.y-.35
	var rack=Stock.new()
	rack.stand(drop)
	rack.tray_body()
	rack.mount(self,"Trestle")
	blocker=StaticBody3D.new()
	blocker.name="ChestBody"; blocker.collision_layer=1; blocker.collision_mask=0
	blocker.set_meta("campaign_target","five_repair_crate")
	var box=CollisionShape3D.new(); box.shape=BoxShape3D.new()
	box.shape.size=Vector3(.47,drop+.073,.304); box.position.y=(.073-drop)*.5
	blocker.add_child(box); add_child(blocker)
	parts=MultiMeshInstance3D.new()
	parts.multimesh=MultiMesh.new()
	parts.multimesh.transform_format=MultiMesh.TRANSFORM_3D
	parts.multimesh.mesh=Metal.build("repair_stock")
	parts.multimesh.instance_count=4
	for i in 4:
		parts.multimesh.set_instance_transform(i,cradle(i))
	parts.name="FourKits"; parts.visibility_range_end=12.; add_child(parts)
	lid=Node3D.new(); lid.name="Book"; lid.position=HINGE; add_child(lid)
	var shell=Stock.new()
	shell.cover(); shell.mount(lid,"Lid")
	var sheet=MeshInstance3D.new(); sheet.name="Etching"
	sheet.mesh=QuadMesh.new(); sheet.mesh.size=Vector2(.382,.191)
	sheet.position=Vector3(0,.157,.0003); sheet.rotation.z=-.012
	var m=StandardMaterial3D.new(); m.roughness=.96; m.metallic_specular=.08
	m.albedo_texture=SCHEME; m.texture_filter=BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	sheet.material_override=m; lid.add_child(sheet)
	work_light=OmniLight3D.new()
	work_light.name="InspectionLamp"; work_light.light_color=Color("ffda98")
	work_light.position=Vector3(0,.172,.035); work_light.omni_range=.58
	work_light.light_specular=.35; work_light.light_energy=.26
	add_child(work_light)
	lid.rotation.x=OPEN

func sync(empty: bool,now: float,sound=null):
	if last==-INF or now<last: opening=0. if empty else 1.
	elif empty:
		# The spring catch in the recording lands 455 ms into the close.
		if sound and opening==1. and now>last and now-last<.23:
			sound.spatial("case_clasp",global_position,-10.)
		opening=move_toward(opening,0.,(now-last)/.49)
	else: opening=1.
	last=now
	if parts.visible==empty:
		parts.visible=not empty
		work_light.visible=not empty
		if empty: blocker.remove_meta("campaign_target")
		else: blocker.set_meta("campaign_target","five_repair_crate")
	var angle=lerpf(PI*.5,OPEN,smoothstep(0.,1.,opening))
	if not is_equal_approx(lid.rotation.x,angle): lid.rotation.x=angle
