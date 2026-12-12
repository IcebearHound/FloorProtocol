extends RefCounted
var c
var warning: Label
var marker: Label3D
const SAFE=[Vector3(-52,-6.4,20.5),Vector3(-28,-6.4,21),Vector3(12,-6.4,21),Vector3(44,-6.4,21),Vector3(68,-6.4,21),Vector3(-46,-6.4,36),Vector3(12,-6.4,36),Vector3(43,-6.4,36),Vector3(0,-6.4,-32),Vector3(26,-6.4,-36),Vector3(34,-6.4,65)]
func setup(chapter,screen: Control):
	c=chapter; warning=c.label("",19); warning.position=Vector2(355,220); warning.size=Vector2(730,95); warning.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER; warning.add_theme_color_override("font_color",Color("e7bd8a")); preload("res://scripts/horror_typography.gd").apply(warning); screen.add_child(warning); warning.hide()
func margin(pos: Vector3) -> float:
	var b=c.residential_space.bounds(c); var at=pos-c.ORIGIN
	return minf(minf(at.x-b.position.x,b.end.x-at.x),minf(at.z-b.position.z,b.end.z-at.z))
func nearest(pos: Vector3) -> Vector3:
	var best=c.ORIGIN+Vector3(12,-6.4,21); var distance=INF
	var candidates=SAFE.duplicate()
	if c.Layout.active(c):
		best=c.Layout.home_point(c,"EntryInside"); candidates=[]
		for home in c.Layout.HOUSES: candidates.append(c.Layout.home_point(c,"Visitor",home)-c.ORIGIN)
		for building in c.map.get_node("Buildings").get_children():
			var entrance=building.get_node_or_null("EntryOutside")
			if entrance: candidates.append(entrance.global_position-c.ORIGIN)
	for point in candidates:
		var at=c.ORIGIN+point
		var ray=PhysicsRayQueryParameters3D.create(at+Vector3.UP*2,at-Vector3.UP,9)
		var hit=c.game.get_world_3d().direct_space_state.intersect_ray(ray)
		if hit.is_empty() or hit.normal.y<.65: continue
		at.y=hit.position.y+.015
		if not c.residential_space.clear_position(c,at): continue
		var d=pos.distance_squared_to(at)
		if d<distance: best=at; distance=d
	return best
func return_player(p):
	var safe=nearest(p.position); p.position=safe; p.target_pos=safe; p.last_safe=safe; p.velocity=Vector3.ZERO; p.motion_guard.air_since=-1
	if not p.local and not c.game.practice: c._boundary_return.rpc_id(p.peer_id,safe)
	c.send_message(p.peer_id,"已返回最近安全点。请沿槐荫里路继续探索。")
func tick():
	if not is_instance_valid(warning): return
	warning.hide()
	if is_instance_valid(marker): marker.hide()
	if not c.active or c.map_kind!="home" or c.failure or c.paused: return
	var p=c.game.local_player
	if not is_instance_valid(p) or p.dev_flying or p.dev_noclip: return
	if c.game.authority:
		for actor in c.game.players.values():
			if actor.dev_flying or actor.dev_noclip or actor.hidden or actor.lift_riding: continue
			var lower=c.residential_space.bounds(c).position.y if c.Layout.active(c) else -10.5
			if margin(actor.position)<0 or actor.position.y<c.ORIGIN.y+lower: return_player(actor)
	if margin(p.position)>=8 or c.game.ui_block or not c.actions.talking.is_empty(): return
	var safe=nearest(p.position)
	warning.text="前方超出社区安全范围\n继续向外移动将返回最近安全点 · 沿 ◇ 标记返回"; warning.show()
	if not is_instance_valid(marker):
		marker=Label3D.new(); marker.name="SafeReturnMarker"; marker.font=load("res://assets/fonts/NotoSansCJKsc-Regular.otf"); marker.font_size=38; marker.pixel_size=.008; marker.billboard=BaseMaterial3D.BILLBOARD_ENABLED; marker.no_depth_test=true; marker.modulate=Color("e7bd8a"); c.map.add_child(marker)
	marker.global_position=safe+Vector3.UP*1.6; marker.text="◇ 安全点\n%s m"%roundi(p.position.distance_to(safe)); marker.show()
