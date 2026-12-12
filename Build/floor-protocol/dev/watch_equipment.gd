extends RefCounted
static func install(scene: Node3D):
	if scene.has_node("BathroomRelay"): return
	var relay=Node3D.new(); relay.name="BathroomRelay"; scene.add_child(relay)
	var lib=load("res://scripts/asset_library.gd").new()
	var radio=lib.place(relay,"horror/radio",Vector3(2.4,1.12,-4.75),.42,-1,PI/2,false); radio.name="BatteryRadio"
	var shelf=MeshInstance3D.new(); shelf.name="WallShelf"; shelf.mesh=BoxMesh.new(); shelf.mesh.size=Vector3(.55,.035,.7); shelf.position=Vector3(2.35,1.1,-4.75)
	shelf.material_override=load("res://dev/residential_art.gd").new().materials().wood; relay.add_child(shelf)
	for z in [-4.98,-4.52]:
		var bracket=MeshInstance3D.new(); bracket.name="ShelfBracket"; bracket.mesh=BoxMesh.new(); bracket.mesh.size=Vector3(.05,.22,.045); bracket.position=Vector3(2.12,.98,z); bracket.material_override=load("res://dev/residential_art.gd").new().materials().metal; relay.add_child(bracket)
