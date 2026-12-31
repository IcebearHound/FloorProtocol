extends RefCounted
var c
var warning: ReturnGauge

class ReturnGauge extends Control:
	const Ink=preload("res://scripts/registry_skin.gd")
	var turn=0.
	var metres=0
	var gap=0.
	func _ready():
		mouse_filter=Control.MOUSE_FILTER_IGNORE
		set_anchors_preset(Control.PRESET_CENTER_TOP)
		offset_left=-201.; offset_right=201.
		offset_top=84.; offset_bottom=174.
	func guide(p,point: Vector3,left: float):
		var delta=point-p.position
		turn=wrapf(p.yaw-atan2(-delta.x,-delta.z),-PI,PI)
		metres=roundi(delta.length())
		gap=maxf(0.,left)
		accessibility_name="距社区边界 %.1f 米，越界自动返回。安全点 %d 米"%[gap,metres]
		show(); queue_redraw()
	func _draw():
		var tint=Ink.RED if gap<2. else Color("ffc783")
		draw_rect(Rect2(41,9,359,72),Color("101519ed"))
		draw_rect(Rect2(91,47,289,1),Color("696455"))
		draw_string(Ink.BODY,Vector2(94,36),"社区边界",HORIZONTAL_ALIGNMENT_LEFT,114,19,tint)
		draw_string(Ink.BODY,Vector2(201,35),"越界自动返回",HORIZONTAL_ALIGNMENT_LEFT,156,16,Ink.MUTED)
		draw_string(Ink.INDEX,Vector2(315,37),"%.1f m"%gap,HORIZONTAL_ALIGNMENT_RIGHT,64,22,tint)
		draw_string(Ink.BODY,Vector2(94,70),"安全点",HORIZONTAL_ALIGNMENT_LEFT,73,16,Ink.INK)
		draw_string(Ink.INDEX,Vector2(167,71),"%d m"%metres,HORIZONTAL_ALIGNMENT_LEFT,72,20,Ink.INK)
		for k in 8:
			var at=Vector2(245+k*17,66)
			var stroke=tint if k<ceili(gap) else Color("3f4441")
			draw_line(at,at+Vector2(4,-11),stroke,10,true)
		var hub=Vector2(45,45)
		draw_circle(hub,44,Color("0c1114f5"))
		draw_arc(hub,39,0,TAU,60,Color(tint,.61),1.6,true)
		for mark in 16:
			var n=Vector2.UP.rotated(TAU*mark/16.)
			draw_line(hub+n*(29 if mark%4==0 else 32),hub+n*36,tint,1.45,true)
		var arrow=PackedVector2Array()
		for d in [Vector2(0,-25),Vector2(13,14),Vector2(0,8),Vector2(-13,14)]:
			arrow.append(hub+d.rotated(turn))
		draw_colored_polygon(arrow,tint)

const SAFE=[Vector3(-52,-6.4,20.5),Vector3(-28,-6.4,21),Vector3(12,-6.4,21),Vector3(44,-6.4,21),Vector3(68,-6.4,21),Vector3(-46,-6.4,36),Vector3(12,-6.4,36),Vector3(43,-6.4,36),Vector3(0,-6.4,-32),Vector3(26,-6.4,-36),Vector3(34,-6.4,65)]
func setup(chapter,screen: Control):
	c=chapter; warning=ReturnGauge.new()
	warning.name="CommunityEdge"; screen.add_child(warning); warning.hide()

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
	var safe=preload("res://scripts/campaign/walking_recovery.gd").beside_party(c,p,nearest(p.position))
	preload("res://scripts/player_motion_guard.gd").place(p,safe,p.yaw)
	if not p.local and not c.game.practice:
		# Retire pre-fall packets on both peers, just like a moving leaf.
		p.trail_revision+=1
		c._door_unstuck.rpc_id(p.peer_id,c.session_clock_epoch,p.trail_revision,p.position)
	c.send_message(p.peer_id,"已返回最近安全点。请沿槐荫里路继续探索。")
func tick():
	if not is_instance_valid(warning): return
	warning.hide()
	if not c.active or c.map_kind!="home" or c.failure or c.paused: return
	var p=c.game.local_player
	if not is_instance_valid(p) or p.dev_flying or p.dev_noclip: return
	if c.game.authority:
		for actor in c.game.players.values():
			if actor.dev_flying or actor.dev_noclip or actor.hidden or actor.lift_riding: continue
			var lower=c.residential_space.bounds(c).position.y if c.Layout.active(c) else -10.5
			if margin(actor.position)<0 or actor.position.y<c.ORIGIN.y+lower: return_player(actor)
	var gap=margin(p.position)
	if gap>=8 or c.game.ui_block or not c.actions.talking.is_empty(): return
	warning.guide(p,nearest(p.position),gap)
