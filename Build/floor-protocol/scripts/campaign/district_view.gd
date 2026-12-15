extends RefCounted
var map_id=0
var lamps=[]
var shop_lamps=[]
var district: Node3D
const Signs=preload("res://scripts/campaign/shop_signs.gd")
var hours_plate: StandardMaterial3D
var daylight: DirectionalLight3D
func collect(node: Node):
	# Room circuits, window spill and the shutter follow their own controls.
	# Their startup energy is often zero, not an authored street-light level.
	if node.name==&"HomeLighting": return
	if node is Light3D:
		if not node.has_meta("authored_energy"): node.set_meta("authored_energy",node.light_energy)
		lamps.append(node)
	for child in node.get_children(): collect(child)
func update(chapter):
	if chapter.map_kind!="home" or not is_instance_valid(chapter.map): return
	if map_id!=chapter.map.get_instance_id():
		map_id=chapter.map.get_instance_id(); lamps.clear()
		district=chapter.map.get_node_or_null("District")
		if not district: return
		collect(district)
		if chapter.Layout.active(chapter):
			collect(chapter.map.get_node("Buildings")); daylight=chapter.map.get_node("Sun")
		else:
			daylight=DirectionalLight3D.new(); daylight.name="DistrictSkyLight"; daylight.rotation_degrees=Vector3(-30,-42,0); daylight.light_color=Color("a2b5c4"); daylight.shadow_enabled=true; district.add_child(daylight)
		var street=chapter.Layout.active(chapter)
		hours_plate=Signs.hours(chapter.map.get_node("Buildings/SixTwelve") if street else district,street)
	if not is_instance_valid(district): return
	var v=chapter.public; var operating=v.stage=="home" and v.day<=5
	daylight.light_energy=maxf(.075,.48-float(v.day)*.055) if v.stage=="home" else .08
	for lamp in lamps:
		var factor=1.0 if v.day<=3 else .35 if v.day<=5 and operating else .06
		if lamp is SpotLight3D: factor=.8 if v.day<=3 else .15
		lamp.light_energy=float(lamp.get_meta("authored_energy"))*factor
	# City lighting and the store's last sales day are not the same.
	var store_open=chapter.five_day.delivery.operating(v) if chapter.five_day.enabled() else operating
	Signs.set_hours(hours_plate,store_open)
