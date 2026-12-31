extends RefCounted
## The same native optical lens serves the actual local Q camera and short-lived
## remote Q sessions. Neither a remote duration nor an unseen visitor verifies a clue.
const LEASE_SECONDS=.65
const PULSE_SECONDS=.2
const TASKS=["D1-01/slip","D2-01/label","D2-01/real_label"]
var _visitor: WeakRef
var v:
	get: return _visitor.get_ref() if _visitor else null
var sessions={}
var proxy: Camera3D
var local_open=false
var pulse=0.0
var reopen=0.0
func setup(visitor):
	if is_instance_valid(proxy): proxy.queue_free()
	_visitor=weakref(visitor); proxy=null; sessions={}; local_open=false; pulse=0.0; reopen=0.0
func now() -> float: return Time.get_ticks_msec()*.001
func identity(id: int) -> String:
	var c=v.c
	if c.game.authority: return str(c.member_tokens.get(id,""))
	if is_instance_valid(c.game.local_player) and int(c.game.local_player.peer_id)==id: return str(c.game.reconnect_token).sha256_text()
	return ""
func clear_progress(token: String):
	if v and v.w:
		for task in TASKS: v.w.interaction.observed.erase(task+"/"+token)
func remove(id: int):
	var row=sessions.get(id,{})
	if not row.is_empty(): clear_progress(str(row.get("token","")))
	sessions.erase(id)
func reset():
	for id in sessions.keys(): remove(int(id))
static func extra_task(row: Dictionary) -> String:
	return "extra/%d/%d"%[int(row.id),int(row.attempts)]
func current_task(view: Dictionary) -> String:
	var f=view.get("five_day",{}); var world=f.get("world",{})
	if f.get("event","")=="D1-01" and v.w.Rules.available(view,v.w.Rules.find_task(view,"slip")) and world.get("actors",{}).get("repair",{}).get("phase","")=="waiting": return "D1-01/slip"
	if v.w.Rules.available(view,v.w.Rules.find_task(view,"label")) and world.get("actors",{}).get("fake_courier",{}).get("phase","")=="waiting": return "D2-01/label"
	if v.w.Rules.available(view,v.w.Rules.find_task(view,"real_label")) and not f.done.has("real_label") and world.get("delivery_placed",false) and not world.get("delivery_received",false) and world.get("actors",{}).get("real_courier",{}).get("phase","") in ["waiting","leaving","left"]: return "D2-01/real_label"
	var ledger=f.get("delivery",{}); var extra=ledger.get("visit",{})
	if not extra.is_empty() and not extra.get("examined",false) and int(view.get("day",5))<5 and preload("res://scripts/campaign/door_conversation.gd").parcel_at_eye(f):
		var actor=world.get("actors",{}).get("optional_courier",{})
		for row in ledger.get("orders",[]):
			if int(row.id)==int(extra.order) and row.status in ["reserved","door"] and not actor.get("chasing",false) and actor.get("phase","") in ["waiting","backing","leaving","left"]: return extra_task(row)
	return ""
func watching(id: int) -> bool:
	if not can_watch(id): return false
	var c=v.c
	if c.game.players[id]==c.game.local_player:
		return c.actions.talking=="visitor" and c.game.pointer.focused and c.game.ui_block and is_instance_valid(c.actions.camera) and c.actions.camera.current
	var row=sessions.get(id,{})
	return row.get("token","") == identity(id) and float(row.get("expires",-1))>now()

# An open eye and an identifiable waybill are separate facts. An eye
# session without an optical task can draw the attack, never earn a clue.
func can_watch(id: int,station: String="visitor") -> bool:
	if not v or not v.c or station!="visitor": return false
	var c=v.c; var p=c.game.players.get(id); var view=c.model.data if c.game.authority else c.public
	if c.paused or c.failure or view.get("stage","")!="home": return false
	if not is_instance_valid(p) or p.downed or p.captured or p.hidden or p.traversing or p.lift_riding or p.restrained(): return false
	if identity(id).length()!=64: return false
	if not c.Layout.contains_home(c,p.global_position,"HouseA"): return false
	var target=c.targets.get("visitor")
	if not is_instance_valid(target) or not c.Reach.accessible(p,target,2.3): return false
	return true
func allowed(id: int,station: String="visitor") -> bool:
	if not can_watch(id,station): return false
	var c=v.c
	return not current_task(c.model.data if c.game.authority else c.public).is_empty()
func request(id: int,action: String,station: String):
	if not v or not v.c or not v.c.game.authority or station!="visitor": return
	if action=="stop": remove(id); return
	if action not in ["open","pulse"] or not can_watch(id,station): remove(id); return
	var token=str(v.c.member_tokens.get(id,"")); var row=sessions.get(id,{}); var task=current_task(v.c.model.data)
	if action=="pulse" and (row.get("token","")!=token or float(row.get("expires",-1))<=now()): remove(id); return
	if row.get("token","")!=token or row.get("task","")!=task or float(row.get("expires",-1))<=now(): remove(id)
	sessions[id]={"token":token,"task":task,"expires":now()+LEASE_SECONDS}
func lens_transform() -> Transform3D:
	return view_pose(v.c)

# All callers look through the same physical aperture, even when there
# is no ticket or delivery to verify.
static func view_pose(c,home: String="HouseA") -> Transform3D:
	var at=c.Layout.home_point(c,"Peephole",home)
	var look=c.Layout.home_point(c,"Visitor",home)+Vector3.UP*1.5
	var outward=look-at; outward.y=0; outward=outward.normalized()
	var offset=0.0; var pivot=c.door_pivot(c.Layout.scoped(home,"home_door"))
	if is_instance_valid(pivot):
		for mesh in pivot.find_children("*","MeshInstance3D",true,false):
			if not mesh.is_visible_in_tree() or not mesh.mesh: continue
			if str(mesh.get_meta("source_node",mesh.name))!="Door": continue
			var box=mesh.mesh.get_aabb()
			for corner in 8:
				var point=box.position+Vector3(box.size.x if corner&1 else 0.0,box.size.y if corner&2 else 0.0,box.size.z if corner&4 else 0.0)
				offset=maxf(offset,(mesh.to_global(point)-at).dot(outward)+.025)
	# The authored v6 anchor sits just inside the 8.6cm leaf. Put the real lens
	# just beyond its measured exterior face, never beyond an arbitrary wall.
	if offset<=.35: at+=outward*offset
	return Transform3D(Basis.looking_at(look-c.Layout.home_point(c,"Peephole",home),Vector3.UP),at)
func camera_visible(camera: Camera3D,id: int,task: String="D2-01/real_label") -> bool:
	var box=v.repair_phone if task=="D1-01/slip" else v.fake_box if task=="D2-01/label" else v.delivery
	var label=v.repair_label if task=="D1-01/slip" else v.fake_label if task=="D2-01/label" else v.delivery_label
	if task.begins_with("extra/"):
		var props=v.w.delivery.optical_props(); box=props.get("box"); label=props.get("label")
	if not is_instance_valid(camera) or not is_instance_valid(box) or not is_instance_valid(label): return false
	if not box.is_visible_in_tree() or not label.is_visible_in_tree(): return false
	# The repair reference is a marker pinned to the OLED. Only its
	# physical screen owns a render layer; the waybill still owns its own.
	var surface=label.get_parent() if label is Marker3D else label
	if not surface is VisualInstance3D or (camera.cull_mask&surface.layers)==0: return false
	var face=label.global_position
	if camera.global_position.distance_to(face)>6 or not camera.is_position_in_frustum(face): return false
	var facing=label.global_basis.z.normalized().dot((camera.global_position-face).normalized())
	if task=="D1-01/slip" and facing<.7: return false
	if label.has_meta("paper_waybill"):
		if facing<.46: return false
		if camera.current and camera!=proxy:
			# A visible frustum alone includes corners behind the brass rim
			# and the lower band covered by subtitles.
			var screen=camera.get_viewport().get_visible_rect().size
			var projected=camera.unproject_position(face)/screen
			if projected.y<.13 or projected.y>.685 or absf(projected.x-.5)*screen.aspect()>.32: return false
	var p=v.c.game.players.get(id)
	var query=PhysicsRayQueryParameters3D.create(camera.global_position,face,9); query.exclude=[p.get_rid()]
	var hit=p.get_world_3d().direct_space_state.intersect_ray(query)
	return hit.is_empty() or hit.collider==box or box.is_ancestor_of(hit.collider)
func observing(id: int,task: String="D2-01/real_label") -> bool:
	var row=sessions.get(id,{})
	if not allowed(id) or row.get("task","")!=task or current_task(v.c.model.data)!=task or row.get("token","")!=v.c.member_tokens.get(id,"!") or float(row.get("expires",-1))<=now(): remove(id); return false
	var c=v.c; var p=c.game.players[id]; var camera: Camera3D
	if p==c.game.local_player:
		if c.actions.talking!="visitor" or not c.game.pointer.focused or not c.game.ui_block or not is_instance_valid(c.actions.camera) or not c.actions.camera.current: remove(id); return false
		camera=c.actions.camera
	else:
		if not is_instance_valid(proxy):
			proxy=Camera3D.new(); proxy.name="DeliveryOpticalLease"; proxy.fov=105; proxy.near=.04; proxy.far=240
			v.props.add_child(proxy); proxy.current=false
		proxy.global_transform=lens_transform(); camera=proxy
	if not camera_visible(camera,id,task): clear_progress(str(row.token)); return false
	return true
func local_tick(delta: float):
	if not v or not v.c: return
	var c=v.c; var p=c.game.local_player
	if c.game.authority:
		for id in sessions.keys():
			if not can_watch(int(id)) or sessions[id].get("token","")!=c.member_tokens.get(int(id),"!") or float(sessions[id].get("expires",-1))<=now(): remove(int(id))
	if not is_instance_valid(p) or not watching(int(p.peer_id)):
		if local_open: c.request("five_delivery_peek","stop","visitor")
		local_open=false; pulse=0.0; reopen=0.0; return
	# Place the actual eye outside the leaf. A player looking down at a
	# parcel controls its viewing angle independently of this origin.
	if allowed(int(p.peer_id)):
		var eye=lens_transform()
		if not local_open: c.actions.camera.global_transform=eye
		else: c.actions.camera.global_position=eye.origin
	if not local_open:
		local_open=true; pulse=PULSE_SECONDS; reopen=PULSE_SECONDS*2; c.request("five_delivery_peek","open","visitor")
	else:
		pulse-=clampf(delta,0,.25); reopen-=clampf(delta,0,.25)
		if pulse<=0:
			pulse=PULSE_SECONDS
			# Re-open idempotently while the real Q stays current. A dropped renew
			# packet or long frame cannot strand a client in an expired session.
			if reopen<=0: reopen=PULSE_SECONDS*2; c.request("five_delivery_peek","open","visitor")
			else: c.request("five_delivery_peek","pulse","visitor")
