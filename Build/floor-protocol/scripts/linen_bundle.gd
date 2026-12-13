extends "res://scripts/campaign/field_hardware.gd"
## One folded bundle from washer 04, in hand and on the bottom of the tote.
static func create() -> Node3D:
	var bundle=load("res://scripts/linen_bundle.gd").new()
	bundle.name="CleanLinen"; bundle.fold()
	return bundle

func fold():
	for i in 4:
		var sheet=preload("res://assets/five-day/authored/canvas.tscn").instantiate()
		add_child(sheet)
		sheet.position=Vector3((i%2)*.004,-.032+i*.021,(i%2)*.009)
		sheet.scale=Vector3(.362,.186,.188)
		var dye=StandardMaterial3D.new()
		dye.albedo_color=Color("e7dfbe") if i%2 else Color("d5caab")
		dye.roughness=.98
		sheet.get_node("canvas").material_override=dye
	for x in [-.092,.092]:
		plate(self,Vector3(x,.046,.003),Vector3(.021,.006,.216),TEAL)
		for z in [-.102,.108]: plate(self,Vector3(x,0,z),Vector3(.021,.091,.007),TEAL)
	var tag=mount(self,Vector3(.033,.051,.017),-.084)
	plate(tag,Vector3.ZERO,Vector3(.132,.004,.082),PAPER)
	plate(tag,Vector3(-.055,.002,0),Vector3(.013,.003,.079),PAINT)
	print_on(tag,Vector3(.004,.0035,0),"04",.059,TEAL).rotation.x=-PI*.5
