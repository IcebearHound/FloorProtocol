extends RefCounted
const Layout=preload("res://scripts/campaign/neighborhood_layout.gd")
static func apply(map: Node3D):
	if map.get_meta("layout_revision","")!="huaiyin-v6" or map.has_meta("bathroom_refinement"): return
	for house in Layout.HOUSES:
		var home=map.get_node("Buildings/"+house); var g=home.get_node("Gameplay")
		var visual=map.get_node("Buildings/"+str(home.get_meta("visual_building")))
		var shift=visual.global_position-map.get_node("Buildings/A02").global_position
		for key in ["EmergencyBox","Pipe"]:
			var old=g.get_node_or_null(key)
			if old: old.free()
		# The original ground-floor refuge remains a story interaction, not storage.
		var bath=g.find_children("*","Area3D",true,false).filter(func(n):return n.get_meta("campaign_target","")==Layout.scoped(house,"bath"))[0]
		bath.set_meta("title","内门联络处")
		var cabinet=visual.get_node("Washbasin_07_001")
		var bounds: AABB=cabinet.global_transform*cabinet.mesh.get_aabb()
		var area=Area3D.new(); area.name="EmergencyStorageInteraction"; area.collision_layer=4; area.collision_mask=0; g.add_child(area)
		area.set_meta("campaign_target",Layout.scoped(house,"bath_storage")); area.set_meta("title","应急物资箱 · 二楼大卫生间")
		area.global_position=bounds.get_center()+Vector3(0,-.12,-.36)
		area.set_meta("approach",g.to_local(bounds.get_center()+Vector3(0,-.77,-1.0)))
		var shape=CollisionShape3D.new(); shape.shape=BoxShape3D.new(); shape.shape.size=Vector3(1,.65,.25); area.add_child(shape)
		for name in ["Washbasin_07_001","Washbasin_door_02_001","Washbasin_door_03_001","Washbasin_drawer_04_001","Washbasin_drawer_05_001"]:
			for body in visual.get_node(name).find_children("*","StaticBody3D",true,false): body.set_meta("campaign_target",area.get_meta("campaign_target"))
		var supplies=g.get_node("EmergencySupplies")
		for i in 2:
			var prop=supplies.get_child(i)
			if i==1:
				prop.free(); prop=preload("res://scripts/campaign/spring_bottle.gd").make(); prop.name="ReserveWaterBottle"; supplies.add_child(prop)
			prop.global_basis=Basis.IDENTITY
			var lib=preload("res://scripts/asset_library.gd").new(); var b: AABB=supplies.global_transform*lib.bounds(prop)
			var factor=.20/maxf(b.size.x,maxf(b.size.y,b.size.z)); prop.global_basis=Basis.IDENTITY.scaled(Vector3.ONE*factor)
			b=supplies.global_transform*lib.bounds(prop)
			prop.global_position+=bounds.get_center()+Vector3(-.18 if i==0 else .18,-.35,0)-b.get_center()
		var dock=g.get_node("SpiderDock"); g.set_meta("previous_dock_v1",dock.position)
		g.set_meta("previous_ensuite_dock",g.to_local(map.to_global(Vector3(-13.35,3.84,-27.7))+shift))
		dock.global_position=map.to_global(Vector3(-6.1,3.84,-23.2))+shift
		home.set_meta("upper_bathroom_bounds",AABB(home.to_local(map.to_global(Vector3(-8.8,3.7,-25.3))+shift),Vector3(3.55,3.0,3.85)))
		g.get_node("Dock").free()
		var cradle=preload("res://scripts/campaign/spiderbot_dock.gd").build(g,dock.position)
		var interaction=g.find_children("*","Area3D",true,false).filter(func(n):return n.get_meta("campaign_target","")==Layout.scoped(house,"spider_dock"))[0]
		interaction.global_position=dock.global_position+Vector3.UP*.18; interaction.set_meta("approach",dock.position+Vector3(-.7,0,-.7))
		# Remove the abandoned ground-level duct shell; retain its relay identities.
		for node in g.get_node("SpiderbotDuct").get_children():
			if node.name not in ["duct_relay","landing_relay","DuctEntry","DuctInspect","DuctExit","FoyerInspect"]: node.free()
		preload("res://scripts/campaign/bathroom_window.gd").build(map,visual,g)
		# Preserve the service identity while mounting it in the side controller.
		preload("res://scripts/campaign/spiderbot_dock.gd").fit_relay(g,cradle)
		preload("res://scripts/campaign/house_roof_clearance.gd").apply(visual)
	map.set_meta("bathroom_refinement",5)
