extends RefCounted
var map_id=0
var lamps=[]
var shop_lamps=[]
var district: Node3D
var closed_sign: Label3D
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
		closed_sign=Label3D.new(); closed_sign.name="ShopServiceNotice"; closed_sign.font=load("res://assets/fonts/NotoSansCJKsc-Regular.otf"); closed_sign.font_size=28; closed_sign.pixel_size=.006; closed_sign.outline_size=4
		if chapter.Layout.active(chapter): chapter.map.get_node("Buildings/SixTwelve").add_child(closed_sign); closed_sign.position=Vector3(-1.5,1.5,.5)
		else: district.add_child(closed_sign); closed_sign.position=Vector3(-25.7,1.5,18.18)
	if not is_instance_valid(district): return
	var v=chapter.public; var operating=v.stage=="home" and v.day<=5
	daylight.light_energy=maxf(.075,.48-float(v.day)*.055) if v.stage=="home" else .08
	for lamp in lamps:
		var factor=1.0 if v.day<=3 else .35 if v.day<=5 and operating else .06
		if lamp is SpotLight3D: factor=.8 if v.day<=3 else .15
		lamp.light_energy=float(lamp.get_meta("authored_energy"))*factor
	closed_sign.text="今日营业\n饮水配送 / 店内收银" if operating else "暂停营业\n配送已经停止"
	closed_sign.modulate=Color("e2dcc4") if operating else Color("b2a899")
