extends RefCounted
## The pictograms stay on the equipment. Only one brass key actually
## moves, on an eccentric hinge, between the four receiving sockets.
const Cast=preload("res://scripts/campaign/casting_surface.gd")
const TILE=preload("res://assets/precaution/enamel.png")
const Plan=preload("res://scripts/campaign/house_priority.gd")
const CELLS={"rear":Vector2.ZERO,"lens":Vector2.RIGHT,"store":Vector2.DOWN,"siren":Vector2.ONE}
var plates={}
var key: Node3D
var previous=-1
var turned=0.

func reset():
	plates.clear()
	key=null
	previous=-1
	turned=0.

func install(location: String,parent: Node3D,at: Vector3,angle: float,scale_by: float,layer: int):
	var site=Node3D.new()
	site.name="NightSeal_"+location
	parent.add_child(site)
	site.position=at
	site.rotation.y=angle
	site.scale=Vector3.ONE*scale_by
	var rim=Cast.new()
	# A steel tongue actually meets the keeper / PA shelf above the tag.
	if location=="rear" or location=="siren":
		var length=.114 if location=="rear" else .146
		rim.casting(Vector3(0,length*.5,-.005),Vector3(.044,length,.016),.004,Cast.ZINC)
		rim.casting(Vector3(0,length,-.013),Vector3(.057,.032,.032),.005,Cast.RUBBER)
		rim.stud(Vector3(0,length,.004),.74)
	rim.casting(Vector3.ZERO,Vector3(.153,.134,.012),.016,Cast.RUBBER)
	rim.casting(Vector3(0,0,.006),Vector3(.149,.129,.006),.014,Cast.ZINC)
	rim.casting(Vector3(-.017,0,.010),Vector3(.111,.111,.005),.005,Cast.IRON)
	for dy in [-.05,.05]: rim.stud(Vector3(.053,dy,.008),.55)
	rim.turn(Vector3(.051,0,.009),[Vector2(.021,0),Vector2(.021,.004),Vector2(.016,.008),Vector2(.012,.008),Vector2(.012,0)],Color.WHITE,Cast.COPPER,20,Cast.FACE)
	rim.rod(Vector3(.051,0,.008),Vector3(.051,0,.016),.012,Color.WHITE,Cast.RUBBER,14)
	rim.box(Vector3(.051,0,.017),Vector3(.003,.016,.001),Color("17131a"),Cast.PAINT)
	rim.mount(site,"Rail",layer)
	var tile=MeshInstance3D.new()
	tile.name="VitreousPrint"
	var mesh=QuadMesh.new()
	mesh.size=Vector2.ONE*.104
	var enamel=StandardMaterial3D.new()
	enamel.albedo_texture=TILE
	enamel.uv1_scale=Vector3(.488,.488,1)
	var low=CELLS[location]*.5+Vector2.ONE*.006
	enamel.uv1_offset=Vector3(low.x,low.y,0)
	enamel.roughness=.46
	enamel.texture_filter=BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	enamel.emission_enabled=true
	enamel.emission=Color.WHITE
	enamel.emission_operator=BaseMaterial3D.EMISSION_OP_MULTIPLY
	enamel.emission_texture=TILE
	enamel.emission_energy_multiplier=.34
	mesh.material=enamel
	tile.mesh=mesh
	tile.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	tile.layers=layer
	tile.position=Vector3(-.017,0,.013)
	site.add_child(tile)
	plates[location]=site

func make_key(layer: int):
	key=Node3D.new()
	key.name="NightKey"
	var brass=Cast.new()
	brass.rod(Vector3.ZERO,Vector3(0,0,.022),.009,Color.WHITE,Cast.COPPER,18)
	brass.turn(Vector3(0,0,.006),[Vector2(.016,0),Vector2(.017,.004),Vector2(.016,.012),Vector2(.011,.015),Vector2(0,.015)],Color.WHITE,Cast.COPPER,22,Cast.FACE)
	brass.casting(Vector3(0,.019,.023),Vector3(.016,.063,.015),.006,Cast.COPPER)
	brass.casting(Vector3(0,.046,.024),Vector3(.032,.018,.019),.005,Cast.ORANGE)
	for dx in [-.008,0.,.008]:
		brass.rod(Vector3(dx,.043,.033),Vector3(dx,.049,.033),.0014,Color.WHITE,Cast.ZINC,8)
	brass.stud(Vector3(0,0,.031),.49)
	brass.mount(key,"Thumbturn",layer)

func sync(prep):
	var c=prep.c
	var f=c.public.five_day
	var s=f.world.get("preparation",{})
	if f.event not in ["D4-02","D4-03","D4-04"] or not s.get("stock_received",false):
		for plate in plates.values():
			if is_instance_valid(plate): plate.hide()
		return
	var layer=c.home_lighting.LAYER
	if plates.is_empty():
		var frame=c.targets.five_board_latch
		install("rear",prep.w.root,frame.position+Vector3(-.033,-.10,.026),0.,.67,layer)
		install("store",prep.reserve.locker,Vector3(.09,.21,.196),0.,1.1,layer)
		install("siren",prep.beacon,Vector3(.07,-.392,.066),0.,.73,layer)
	if not plates.has("lens") and is_instance_valid(prep.surveillance.power_unit):
		install("lens",prep.surveillance.power_unit,Vector3(0,.085,-.115),PI,.57,layer)
	for station in Plan.SITES:
		var label=Plan.SITES[station]
		if not plates.has(label): continue
		plates[label].visible=label!="lens" or s.get("backup_connected",false)
	var current=str(s.get("priority",""))
	var changed=previous>=0 and previous!=int(s.get("priority_rev",0))
	previous=int(s.get("priority_rev",0))
	if not plates.has(current):
		if is_instance_valid(key) and key.visible:
			if changed: c.game.sound.spatial("switch",key.global_position,-15.)
			key.hide()
		return
	var here=plates[current]
	if not is_instance_valid(key):
		make_key(layer)
		here.add_child(key)
		turned=0. if changed else 1.
	elif key.get_parent()!=here:
		key.reparent(here,false)
		turned=0.
	key.visible=true
	key.position=Vector3(.051,0,.017)
	if changed:
		c.game.sound.spatial("battery_insert",here.global_position,-15.)
		turned=0.
	turned=move_toward(turned,1.,here.get_process_delta_time()*4.)
	key.rotation.z=lerpf(-1.45,0.,smoothstep(0.,1.,turned))
	key.position.z+=.027*(1.-smoothstep(0.,.42,turned))
