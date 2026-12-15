extends "res://dev/qa_spring_bottle.gd"
## Inventory solids, no staged replacement meshes. Both camera turns include
## the same serving at the instant after it has touched the mouth.
const Meals=preload("res://scripts/campaign/counter_meals.gd")
const Setting=preload("res://scripts/campaign/opposite_setting.gd")
const Service=preload("res://scripts/campaign/safe07_counter_service.gd")
const Menu=preload("res://scripts/campaign/food_catalog.gd")

func run():
	var library=Library.new()
	var served={}
	var shelves=[]
	for key in Meals.MENU:
		var start=Time.get_ticks_usec()
		var prop=Props.create(key,library)
		var first=Time.get_ticks_usec()-start
		var other=prop.duplicate()
		var body=prop.get_child(0)
		served[key]=prop
		var bounds=library.bounds(prop)
		var gid=body.mesh
		check(Menu.DEFINITIONS.has(key) and Meals.dishes[key]==gid and geometry(gid),"solid and surfaced: "+key)
		check(bounds.size.x<.21 and bounds.size.y<.10 and bounds.size.z<.19 and bounds.size.x>.075 and bounds.position.y<-.025,"hand-sized portion: "+key)
		start=Time.get_ticks_usec()
		Meals.tasted(prop,key,true)
		var after=Time.get_ticks_usec()-start
		var small=library.bounds(prop)
		print("KITCHEN ",key," usec ",first,"/",after," box ",bounds.size," min ",small.position.y-bounds.position.y)
		check(body.mesh!=gid and other.get_child(0).mesh==gid and geometry(body.mesh),"one real bite, not the neighbour's: "+key)
		check(absf(bounds.position.y-small.position.y)<.0004,"foot or lower crust stays on the hand: "+key)
		Meals.tasted(prop,key,false)
		check(body.mesh==gid,"return a full portion: "+key)
		shelves.append(prop)
		root.add_child(prop)
		other.free()
	var dishes=[]
	for i in 3:
		var dish=Node3D.new()
		root.add_child(dish)
		var ware=Setting.porcelain()
		dish.add_child(ware)
		Service.fill_bowl(dish)
		var rice=dish.get_node("RiceAndStew")
		Setting.set_portion(rice,1.-i*.5)
		check(rice.visible==(i<2) and geometry(ware.mesh) and geometry(rice.mesh),"SAFE-07 one serving: "+str(i))
		check(absf(ware.get_aabb().position.y+.035)<.0001 and absf(ware.get_aabb().size.x-.27)<.0001,"keep the handoff, pencil line and ticket placement")
		check(ware.mesh.surface_get_material(0).albedo_texture==Setting.ENAMEL,"printed reminder under the food")
		dish.hide()
		dish.position=Vector3((i-1)*.305,0.,0.)
		dish.rotation.x=.95
		dishes.append(dish)
	check(dishes[0].get_child(1).mesh==dishes[2].get_child(1).mesh and dishes[1].get_child(1).position.y<-.02,"shared mesh, separate real and reflected waterlines")
	if DisplayServer.get_name()!="headless":
		setup_light()
		var camera=root.get_camera_3d()
		camera.position=Vector3(0,0,1.)
		camera.rotation=Vector3.ZERO
		camera.fov=29
		for i in shelves.size():
			var prop=shelves[i]
			prop.rotation=Vector3(.93 if i<4 else .55,.21,0)
			prop.position=Vector3((i-1.5 if i<4 else (i-5)*1.19)*.205,.107 if i<4 else -.108,0.)
		await frames(7)
		await capture("servings")
		for prop in shelves:prop.rotation=Vector3(.12,.22,0)
		await frames(4)
		await capture("china")
		for key in served:
			Meals.tasted(served[key],key,true)
			served[key].rotation=Vector3(.77 if key in ["food","curry","dumplings","noodle_soup"] else .49,.34 if key=="dumplings" else .91,0.)
		await frames(4)
		await capture("tasted")
		for prop in shelves:prop.hide()
		for dish in dishes:dish.show()
		camera.fov=34.
		await frames(4)
		await capture("one")
		for dish in dishes:dish.rotation.x=.012
		await frames(4)
		await capture("outside")
	print("KITCHEN_SAMPLES ",tests," checks ",faults," failures")
	quit(int(faults>0))
