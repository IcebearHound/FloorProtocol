extends RefCounted
## Small wares in their surveyed local frames. The shop hosts own the V8
## offset, the ward decks own elevation and the house owns the lamp layer.
const STOCK=preload("res://assets/neighborhood_life/rounds.glb")
const Street=preload("res://scripts/campaign/street_visibility.gd")
const LOBBY="Buildings/B01/Clinic2013"
const LABS="Buildings/B01/HospitalUpper/Floor2/Clinic2013"
const WARD="Buildings/B01/HospitalUpper/Floor3/Clinic2013"
const HOME="Buildings/HouseA"
const ROOMS={
	LOBBY:["Reception","ClosedFee","Dispensary","ClosedRx","Waiting","Consultation","Infusion"],
	LABS:["Samples","ClosedDraw","ClosedLab","Paediatrics","Records"],
	WARD:["Station","Family","Bedside","Night"],
	HOME:["Bedroom","Living"],
	"Buildings/NPCResidence/PostBoxes":["Mail"],
	"BreakfastService":["Diner"],"TillFittings":["Grocer"],"WashHouse":["Laundry"]
}

static func install(map: Node3D,layer: int):
	var skin=ShaderMaterial.new()
	skin.shader=preload("res://shaders/neighborhood_life.gdshader")
	skin.set_shader_parameter("prints",preload("res://assets/neighborhood_life/effects.png"))
	skin.set_shader_parameter("enamel",preload("res://assets/neighborhood_life/windows.png"))
	skin.set_shader_parameter("labs",preload("res://assets/neighborhood_life/labs.png"))
	skin.set_shader_parameter("desk_art",preload("res://assets/neighborhood_life/desk.png"))
	skin.set_shader_parameter("keybed",preload("res://assets/neighborhood_life/keybed.png"))
	skin.set_shader_parameter("forms",preload("res://assets/neighborhood_life/clinic_forms.png"))
	skin.set_shader_parameter("grain",preload("res://assets/fieldwork/old_zinc.png"))
	var refits=map.get_meta("thermal_refits",[])
	var pieces=STOCK.instantiate()
	var meshes={}
	for source in pieces.find_children("*","MeshInstance3D",true,false):
		meshes[str(source.name).trim_prefix("LS_")]=source.mesh
	for path in ROOMS:
		var parent=map.get_node_or_null(path)
		if not parent: continue
		for key in ROOMS[path]:
			var part=MeshInstance3D.new()
			part.name="CalendarPocket" if key=="Bedroom" else key
			part.mesh=meshes[key]
			part.material_override=skin
			part.layers=layer if path==HOME else 1
			part.gi_mode=GeometryInstance3D.GI_MODE_DISABLED
			part.visible=not key.begins_with("Closed")
			if key.begins_with("Closed"): part.set_meta("gameplay_dynamic",true)
			if key in ["Reception","Dispensary","Samples"] or key.begins_with("Closed"):
				# Do not fade an open/closed indicator in the lobby sightline.
				Street.landmark(part)
			else:
				Street.detail(part,14. if key in ["Station","Infusion","Paediatrics"] else 10.)
			parent.add_child(part)
			refits.append(part)
	map.set_meta("thermal_refits",refits)
	pieces.free()
	if map.has_node(LOBBY):
		preload("res://scripts/campaign/clinic_gallery.gd").install(map,map.get_node(LOBBY),map.get_node(LABS),meshes)
		preload("res://scripts/campaign/clinic_windows.gd").furnish(map)
