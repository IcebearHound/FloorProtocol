extends RefCounted
## Clothing is per member; hiding and occupancy are validated by the host.
const LABELS=["原来的衣服","苔灰便服","浅色便服"]
const COLORS=[Color.WHITE,Color("495e55"),Color("b5aa90")]
const POCKET=Vector3(-2.53,0,-6.65)
const EXIT=Vector3(-3.4,0,-6.65)
var c
var door_time=0.0
var occupied_house={}
var cabinets=preload("res://scripts/campaign/cabinet_controller.gd").new()

func hidden(p) -> bool: return p.hidden and p.hide_key=="home_wardrobe"
func reset():
	cabinets.c=c; cabinets.reset()
	for p in c.game.players.values():
		if hidden(p): p.hidden=false; p.hide_key=""; p.collision_mask=9
	door_time=0
	occupied_house.clear()
func transact(id: int,value: String,station: String="wardrobe"):
	var p=c.game.players[id]
	cabinets.c=c
	if is_instance_valid(cabinets.rig(station)) or (value=="leave" and cabinets.sessions.has(id)):
		if value!="change": cabinets.transact(id,value,station); return
	var house=c.Layout.house_for_key(station)
	if value=="leave" and hidden(p):
		var at=p.hide_return if c.Layout.active(c) else c.ORIGIN+EXIT
		var query=p.motion_guard.query(at); query.collision_mask=11; query.exclude=[p.get_rid()]
		if not p.get_world_3d().direct_space_state.intersect_shape(query,1).is_empty(): c.send_message(id,"衣柜前有同伴，请让出一步。"); return
		p.hidden=false; p.hide_key=""; p.collision_mask=9; p.position=at; p.target_pos=at; p.last_safe=at; p.velocity=Vector3.ZERO; door_time=.65
		occupied_house.erase(id); c.five_day.Hunt.reset_cover(c,id)
		c.send_message(id,"已离开衣柜。"); c.sync_state(); return
	if value not in ["change","hide"] or hidden(p) or c.map_kind!="home" or c.public.stage not in ["home"]: return
	var target=c.targets.get(station)
	if not is_instance_valid(target) or not c.Reach.accessible(p,target,2.0): c.send_message(id,"请走到卧室衣柜前。"); return
	if c.Household.carrying(c.public,id): c.send_message(id,"先放下手提物品。"); return
	for other_id in c.game.players:
		if hidden(c.game.players[other_id]) and occupied_house.get(other_id,"HouseA")==house: c.send_message(id,"衣柜里已经有人。"); return
	if value=="change":
		p.home_outfit=(p.home_outfit+1)%LABELS.size(); apply_outfit(p); door_time=1.1
		c.remember_member(id); c.model.save_game(); c.send_message(id,"已换上"+LABELS[p.home_outfit]+"。"); c.sync_state(); return
	var hunter=c.five_day.Hunt.witness(c.five_day,p)
	if hunter.is_empty() and c.five_day.watched_at_closet(p):
		c.send_message(id,"它正看着你。先绕过墙角，再躲进柜子。"); return
	p.hide_return=c.Layout.home_point(c,"WardrobeReturn",house) if c.Layout.active(c) else c.ORIGIN+EXIT; p.hide_yaw=PI/2
	p.hide_witnessed=is_instance_valid(c.pursuer) and c.game.clear_line(c.pursuer.global_position+Vector3.UP,p.global_position+Vector3.UP)
	p.hidden=true; p.hide_key="home_wardrobe"; p.collision_mask=0; p.velocity=Vector3.ZERO
	p.position=c.Layout.home_point(c,"WardrobePocket",house) if c.Layout.active(c) else c.ORIGIN+POCKET; p.target_pos=p.position; p.yaw=p.hide_yaw; p.rotation.y=p.yaw
	occupied_house[id]=house; c.five_day.Hunt.reset_cover(c,id)
	if not hunter.is_empty(): cabinets.catch_wardrobe(p,station,hunter)
	else: c.send_message(id,"躲进衣柜。按 Esc 离开。")
	c.sync_state()

func apply_outfit(p):
	var actor=p.avatar
	if actor.get_meta("home_outfit",-1)==p.home_outfit and actor.get_meta("outfit_model",0)==actor.model.get_instance_id(): return
	actor.set_meta("home_outfit",p.home_outfit); actor.set_meta("outfit_model",actor.model.get_instance_id())
	for node in actor.model.find_children("*","MeshInstance3D",true,false):
		if not node.skin or not node.mesh: continue
		var rig=node.get_node_or_null(node.skeleton) as Skeleton3D
		if not rig: continue
		if not node.has_meta("outfit_original"):
			node.set_meta("outfit_original",node.mesh)
			var materials=[]
			for s in range(node.mesh.get_surface_count()): materials.append(node.get_active_material(s))
			node.set_meta("outfit_materials",materials)
		var original: ArrayMesh=node.get_meta("outfit_original")
		var materials: Array=node.get_meta("outfit_materials")
		if p.home_outfit==0:
			node.mesh=original
			for s in range(materials.size()): node.set_surface_override_material(s,materials[s])
			continue
		if original.surface_get_name(0)=="garment":
			# The detailed body already carries a cloth mask. Share its Skin,
			# including custom face motion data and unpainted accessories.
			node.set_meta("outfit_masked",original)
			var tailored=materials[0].duplicate()
			tailored.set_shader_parameter("cloth_color",COLORS[p.home_outfit])
			node.set_surface_override_material(0,tailored)
			continue
		if not node.has_meta("outfit_masked"):
			var masked=ArrayMesh.new()
			for s in range(original.get_surface_count()):
				var arrays=original.surface_get_arrays(s).duplicate(true)
				var vertices=arrays[Mesh.ARRAY_VERTEX]; var bones=arrays[Mesh.ARRAY_BONES]; var weights=arrays[Mesh.ARRAY_WEIGHTS]
				var colors=arrays[Mesh.ARRAY_COLOR]
				if colors==null:
					colors=PackedColorArray(); colors.resize(vertices.size()); colors.fill(Color.BLACK)
				var stride=int(bones.size()/maxi(1,vertices.size())) if bones!=null else 0
				for v in range(vertices.size()):
					var cloth=0.0
					for j in range(stride):
						var bind=int(bones[v*stride+j]); var bone=node.skin.get_bind_bone(bind)
						if bone<0: bone=rig.find_bone(node.skin.get_bind_name(bind))
						if bone<0: continue
						var tag=actor.Motion.tag(rig.get_bone_name(bone))
						var bone_name=rig.get_bone_name(bone).to_lower()
						if tag in ["hips","spine","chest","left_thigh","right_thigh","left_shin","right_shin","left_arm","right_arm","left_forearm","right_forearm"] or "shoulder" in bone_name: cloth+=weights[v*stride+j]
					colors[v].r=1.0 if cloth>.5 else 0.0
				arrays[Mesh.ARRAY_COLOR]=colors
				masked.add_surface_from_arrays(original.surface_get_primitive_type(s),arrays,[],{},original.surface_get_format(s)&Mesh.ARRAY_FLAG_USE_8_BONE_WEIGHTS)
			node.set_meta("outfit_masked",masked)
		node.mesh=node.get_meta("outfit_masked")
		for s in range(materials.size()):
			var source=materials[s]
			if source is ShaderMaterial and source.shader==preload("res://shaders/cast_detail.gdshader"):
				var tailored=source.duplicate()
				tailored.set_shader_parameter("cloth_color",COLORS[p.home_outfit])
				node.set_surface_override_material(s,tailored)
				continue
			node.set_surface_override_material(s,source)
			if not source is StandardMaterial3D or not source.albedo_texture: continue
			var mat=ShaderMaterial.new(); mat.shader=preload("res://shaders/wardrobe_cloth.gdshader")
			mat.set_shader_parameter("atlas",source.albedo_texture); mat.set_shader_parameter("base_color",source.albedo_color); mat.set_shader_parameter("cloth_color",COLORS[p.home_outfit]); node.set_surface_override_material(s,mat)

func tick(delta: float):
	cabinets.c=c; cabinets.tick(delta)
	door_time=maxf(0,door_time-delta)
	for p in c.game.players.values(): apply_outfit(p)
	if c.map_kind!="home" or not is_instance_valid(c.map): return
	var cabinet=c.map.get_node_or_null("HouseWardrobe")
	if not cabinet: return
	var occupied=c.game.players.values().any(func(p): return hidden(p))
	var pried=c.game.players.values().any(func(p): return hidden(p) and p.hide_cabinet.get("phase","") in cabinets.Pull.OPEN)
	for key in ["LeftDoor","RightDoor"]:
		var leaf=cabinet.get_node_or_null(key)
		if leaf: leaf.position.x=move_toward(leaf.position.x,(-.72 if key=="LeftDoor" else .72) if pried or (door_time>0 and not occupied) else (-.49 if key=="LeftDoor" else .49),delta*1.5)
