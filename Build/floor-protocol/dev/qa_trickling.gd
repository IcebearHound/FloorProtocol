extends "res://dev/qa_return_lane.gd"
## The overlaid effect must disappear with the real breakable pane.
var weather

func verify(label: String):
	var front=weather.forecast()
	for skin in weather.glazing:
		var rainfall=skin.get_shader_parameter("storm")
		check(Vector2(rainfall.x,rainfall.y).is_equal_approx(front) and skin.get_shader_parameter("map_origin").is_equal_approx(c.map.global_position),label+" a continuous waterline in district coordinates")

func drill():
	await create_timer(.57).timeout
	c.campaign_inventory.equip("none")
	home=c.map.get_node("Buildings/HouseA")
	room=home.get_node("FerryLane")
	weather=c.neighborhood_environment.weather
	if not check(is_instance_valid(weather) and not weather.glazing.is_empty(),"authored residential glass found"): return
	var bay=c.five_day.window
	var leaves=bay.pane_parts.get_children()
	check(leaves.size()==3 and leaves.all(func(leaf): return leaf.material_override in weather.glazing),"all three clipped panes share the live front")
	var north=c.map.get_node("Buildings/A02/Glass_006")
	var west=c.map.get_node("Buildings/A03/Glass_007")
	check(north.get_active_material(0) in weather.glazing and west.get_active_material(0) in weather.glazing,"both dwellings receive weather, not just the gameplay window")
	var near=Vector3(4.927,.56,.675)
	var right=Vector3(5.934,1.91,.431)
	var walk=Vector3(2.,.56,3.09)
	var door=Vector3(.5,1.71,5.82)
	verify("dry")
	await spot("clear",near,right)
	await arrive("D1-05",1)
	verify("dusk")
	await spot("dusk",near,right)
	await arrive("D2-04",2)
	verify("shower")
	await spot("night",near,right)
	await spot("entry",walk,door)
	var save=c.public
	c.public=save.duplicate(true)
	c.public.five_day.world.window={"broken":true,"clean":true}
	c.public.five_day.branches.glass_repaired=false
	bay.update()
	check(not bay.pane.visible and not bay.collision.collision_layer and leaves.filter(func(piece): return piece.visible).size()==2,"no floating water in the hole")
	c.public.five_day.branches.glass_repaired=true
	bay.update()
	check(bay.pane.visible and bay.pane.material_override in weather.glazing and bay.collision.collision_layer==1,"new pane catches the rain")
	c.public=save
	bay.update()
	await arrive("D3-01",3)
	verify("residual")
	await spot("after",near,right)
	await arrive("D5-02",5)
	verify("dry again")
