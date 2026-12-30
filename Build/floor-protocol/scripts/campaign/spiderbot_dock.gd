extends RefCounted
## The original controller, charger and contacts accept a raised induction bed.
const Bed=preload("res://scripts/campaign/induction_bed.gd")
const SCENE=preload("res://assets/devices/spiderbot_dock.tscn")
static func build(parent: Node3D,at: Vector3) -> Node3D:
	var dock=SCENE.instantiate() as Node3D
	dock.name="Dock"; parent.add_child(dock); dock.position=at
	Bed.new().fit(dock)
	return dock

static func fit_relay(gameplay: Node3D,dock: Node3D):
	var relay=gameplay.get_node_or_null("SpiderbotRoute/duct_relay")
	if not relay: return
	relay.global_transform=dock.get_node("RelayMount").global_transform
	var housing=relay.get_node("Housing") as MeshInstance3D
	var mesh=BoxMesh.new(); mesh.size=Vector3(.096,.034,.012)
	housing.mesh=mesh; housing.transform=Transform3D.IDENTITY
	var indicator=relay.get_node("Indicator") as MeshInstance3D
	var lens=CylinderMesh.new(); lens.top_radius=.008; lens.bottom_radius=.008; lens.height=.004; lens.radial_segments=16
	indicator.mesh=lens; indicator.transform=Transform3D(Basis(Vector3.RIGHT,PI*.5),Vector3(-.030,0,.009))

static func apply(map: Node3D):
	# Prepared layout packages may already contain the older circular charger.
	if map.has_meta("spiderbot_dock_polished") or not map.has_node("Buildings/HouseA/Gameplay/Dock"): return
	for house in ["HouseA","HouseB"]:
		var gameplay=map.get_node_or_null("Buildings/"+house+"/Gameplay")
		if not gameplay or not gameplay.has_node("Dock"): continue
		var old=gameplay.get_node("Dock") as Node3D; var pose=old.transform
		if old.get_meta("design_revision","")!="v088-industrial-polish-1":
			old.free(); old=build(gameplay,pose.origin); old.transform=pose
		Bed.new().fit(old)
		fit_relay(gameplay,old)
	map.set_meta("spiderbot_dock_polished",true)

static func set_status(dock: Node3D,state: String):
	if dock.get_meta("display_state","")==state: return
	dock.set_meta("display_state",state)
	var light=dock.get_node("StatusLamp") as MeshInstance3D
	if not dock.has_meta("status_material_unique"):
		light.material_override=light.get_active_material(0).duplicate()
		dock.get_node("EdgeLights").material_override=light.material_override
		dock.set_meta("status_material_unique",true)
	var material=light.material_override as StandardMaterial3D
	var color=Color("a9cfc1") if state=="charged" else Color("edd6a1") if state=="charging" else Color("647e87")
	material.albedo_color=color; material.emission=color
	material.emission_energy_multiplier=0. if state=="offline" else .8 if state in ["charged","charging"] else .25
	dock.get_node("StatusText").text={"charged":"FULL","charging":"CHARGE","standby":"STANDBY","offline":"OFF"}.get(state,"STANDBY")
