extends RefCounted
const Space=preload("res://scripts/campaign/campaign_space.gd")
const Posts=preload("res://scripts/campaign/camera_watch_posts.gd")
const Shift=preload("res://scripts/campaign/camera_watch_shift.gd")
const Household=preload("res://scripts/campaign/household_tasks.gd")
var shift=Shift.new()
const Flow=preload("res://scripts/campaign/camera_watch_flow.gd")
const Evidence=preload("res://scripts/campaign/optical_evidence.gd")
var flow=Flow.new()
## Layout offsets stay fixed for the life of one map. Sample them once,
## not again for each installed lens on every physics step.
var sites_on_map={}
var SITES:
	get: return sites_on_map if not sites_on_map.is_empty() else site_layout()

func site_layout() -> Dictionary:
	return {
	"room0":[Space.point(c,"A02",Vector3(-11.1,6.938,-24.6)),Space.point(c,"A02",Vector3(-11.94,5.22,-25.27)),Space.point(c,"A02",Vector3(-10.65,3.85,-25.35)),"西卧室门外"],
	"room1":[Space.point(c,"A02",Vector3(-10.4,6.938,-24.8)),Space.point(c,"A02",Vector3(-9.6,4.9,-26.2)),Space.point(c,"A02",Vector3(-10.42,3.85,-25.55)),"南卧室门外"],
	"room2":[Space.point(c,"A02",Vector3(-10.5,6.938,-23.35)),Space.point(c,"A02",Vector3(-9.5,4.9,-22)),Space.point(c,"A02",Vector3(-10.35,3.85,-24.7)),"北卧室门外"],
	"garage":[Space.point(c,"A02",Vector3(-16.5,3.602,-24.2)),Space.point(c,"A02",Vector3(-16.5,1,-19.1)),Space.point(c,"A02",Vector3(-16.5,.18,-23.35)),"车库与卷帘出口"],
	"yard":[Space.point(c,"A02",Vector3(-18.6,2.65,-18.91)),Space.point(c,"A02",Vector3(-16.95,1,-17.05)),Space.point(c,"A02",Vector3(-19.2,.15,-17.9)),"车库外与侧院"],
	"post":[Space.point(c,"B07",Vector3(-39.8,3.055,64.02)),Space.point(c,"B07",Vector3(-38.15,1.1,60.2)),Space.point(c,"B07",Vector3(-39.8,.19,63.35)),Posts.LABELS.post],
	"market":[Space.point(c,"B05",Vector3(6.7,4.566,-75.25)),Space.point(c,"B05",Vector3(4.58,2.18,-77.63)),Space.point(c,"B05",Vector3(6.7,.73,-76.1)),Posts.LABELS.market],
	"diner":[Space.point(c,"B03",Vector3(-90.5,4.084,-72.4)),Space.point(c,"B03",Vector3(-87.8,1.3,-68.2)),Space.point(c,"B03",Vector3(-90.5,.23,-71.9)),Posts.LABELS.diner],
	"booth":[Space.point(c,"A09",Vector3(-17.6,2.6,45.55)),Space.point(c,"A09",Vector3(-20.5,1.1,49.6)),Space.point(c,"A09",Vector3(-18.4,.16,45.55)),Posts.LABELS.booth]
}
var _world: WeakRef
var w:
	get: return _world.get_ref() if _world else null
	set(value): _world=weakref(value)
var c
var mounts={}
var rings={}
var sessions={}
var watch_key=""
var watch_action=""
var watch_at=-1.0
var archive_at=-1.0
const Monitor=preload("res://scripts/campaign/coverage_tester.gd")
var active_sites=null
const Calls=preload("res://scripts/campaign/camera_calls.gd")
var calls=Calls.new()
var last_pin=""
var power_unit: Node3D
var monitor: Monitor
var suggested=""

func setup(world):
	w=world; c=w.c; mounts={}; rings={}; sessions={}; watch_key=""; watch_at=-1.0
	sites_on_map=site_layout()
	var sites=sites_on_map
	for key in sites:
		var row=sites[key]; var at=row[0]; var normal=Vector3.DOWN
		var ray: PhysicsRayQueryParameters3D
		if key=="yard":
			normal=Vector3.BACK
			ray=PhysicsRayQueryParameters3D.create(c.ORIGIN+at+normal*.4,c.ORIGIN+at-normal*.4,1)
		elif key in Posts.STREET:
			ray=PhysicsRayQueryParameters3D.create(c.ORIGIN+at-Vector3.UP*.55,c.ORIGIN+at+Vector3.UP*.55,1)
		else: ray=PhysicsRayQueryParameters3D.create(c.ORIGIN+row[2]+Vector3.UP*1.6,c.ORIGIN+row[2]+Vector3.UP*3.6,1)
		var hit=c.game.get_world_3d().direct_space_state.intersect_ray(ray)
		# The vendor plate is already offset to seat its back on this surface.
		# A second stand-off left every ceiling socket floating by two centimetres.
		if not hit.is_empty(): at=hit.position-c.ORIGIN; normal=hit.normal
		mounts[key]=at
		w.anchor("camera_"+key,row[3]+" · 摄像头安装位",at,row[2]); c.targets["camera_"+key].set_meta("surface_normal",normal)
		var base=preload("res://scripts/campaign/camera_mount.gd").build_base(w.root,at,c.ORIGIN+row[1],normal); base.name="FiveCameraBase_"+key
		rings[key]=preload("res://scripts/campaign/patrol_lens.gd").empty_socket(base)
		c.home_lighting.prepare_camera(base,key)
		# Room preparation removes emission from housings. Keep the
		# removable work ring legible even during a mains outage.
		rings[key].set_surface_override_material(1,rings[key].mesh.surface_get_material(1))
	Monitor.place(w)
	active_sites=null; monitor=null
	calls.bind(c,mounts)
	sync_sites()

func restore():
	shift.reset(c)
	flow=Flow.new()
	sites_on_map={}
	power_unit=null
	monitor=null
	calls.restore()
	active_sites=null; suggested=""; mounts={}; rings={}; sessions={}; watch_key=""; watch_at=-1.0; archive_at=-1.0

func required() -> Array:
	return Posts.required(w.preparation.rooms(),c.game.players.size())

func views() -> Dictionary:
	var result={}
	for key in mounts: result[key]=[c.ORIGIN+mounts[key],c.ORIGIN+SITES[key][1]]
	return result

func install(id: int,key: String) -> bool:
	if key not in SITES: return false
	var f=c.model.data.five_day; var p=c.game.players.get(id)
	if f.event!="D4-02" or not f.done.has("pickup") or key not in required(): c.send_message(id,"先去驿站领设备。打开手机「家庭」，点空位就能找到安装点。"); return true
	if not is_instance_valid(p) or not c.Reach.accessible(p,c.targets["camera_"+key]): return true
	if c.model.data.cameras.has(key): return true
	if not c.model.spend("camera"): c.send_message(id,"摄像头库存不足，回驿站补领本次队伍所需设备。"); return true
	c.model.data.cameras[key]={"battery":120.0,"online":true,"installed_at":c.model.data.total_time,"yaw":0.0}
	c.model.data.flags.terminal_unlocked=true
	w.commit()
	return true

func viewed(id: int,action: String,key: String):
	if action.begins_with("identify:") or action.begins_with("video:"):
		identify(id,action,key)
		return
	if c.model.data.five_day.event=="D5-04": w.refuge.viewed(id,action,key); return
	shift.receive(c,id,action,key)
	if action.begins_with("signal:"): return
	if c.model.data.five_day.event=="D4-04": w.lure.viewed(id,action,key); return
	if action=="stop":
		if sessions.get(id,{}).get("key","")==key: sessions.erase(id)
		return
	if c.model.data.five_day.event=="D4-03": w.intrusion.viewed(id,action,key); return
	var p=c.game.players.get(id); var f=c.model.data.five_day
	if f.event!="D4-02" or not f.world.get("preparation",{}).get("backup_connected",false): return
	if not c.phone_power.household_link(id) and not c.phone_power.online(id): sessions.erase(id); return
	if not is_instance_valid(p) or p.downed or p.hidden or p.traversing or float(c.phone_power.state(id).get("level",100))<=0 or key not in SITES or not c.model.data.cameras.has(key): return
	if not preload("res://scripts/campaign/household_tasks.gd").camera_online(c.model.data,key): c.send_message(id,"当前画面已离线，请检查备用电源和这台摄像头的状态。"); return
	if action not in ["start","watch"]: return
	var now=float(c.model.data.total_time); var token=c.member_tokens.get(id,"")
	var s=sessions.get(id,{})
	if s.get("key","")!=key or s.get("token","")!=token or now-float(s.get("last",-1))>.65:
		s={"key":key,"at":now,"last":now,"token":token}; sessions[id]=s
	s.last=now
	if action!="watch" or now-float(s.at)<1.5: return
	var state=f.world.get("preparation",{})
	if not state.has("viewed"): state["viewed"]=[]
	if key in state.viewed: return
	state.viewed.append(key)
	# A short inspection may finish while teammates are still looking.
	# Don't ask the resident to switch away and break a live vote.
	if not Shift.pending(f,c.game.players.size()):
		c.send_message(id,"车库已检查，其他摄像头会自动检测。" if key=="garage" else "已看清"+str(SITES[key][3])+"。")
	w.commit()

# A click names one person in one exposure. It is never a relay pulse,
# a camera installation check, or evidence of an empty door.
func identify(id: int,action: String,key: String):
	var f=c.model.data.five_day
	var parts=action.split(":")
	if parts.size()!=4 or parts[1]!=f.event or not c.model.data.cameras.has(key): return
	var subject=parts[2]; var stamp=parts[3]
	var actor=f.world.actors.get(subject,{})
	if actor.is_empty() or not c.phone_power.can_operate(id) or c.game.players[id].captured: return
	var local=id==c.game.multiplayer.get_unique_id()
	var live=stamp=="live"
	var library=parts[0]=="video"
	if library and live: return
	var at=float(c.model.data.total_time)
	var boxes={}
	if live:
		if not Shift.live(c,id,key) or (local and live_channel(c)!=key): return
		boxes=targets(f,key)
		if not boxes.has(subject): return
	else:
		if not stamp.is_valid_float() or not is_finite(float(stamp)) or float(stamp)<0 or float(stamp)>at+.000001: return
		at=float(stamp)
		var mode="screen" if library else "monitor"
		if c.phone_power.modes.get(id,"")!=mode or not c.phone_power.carried(id) or c.phone_power.level_for(id)<=0: return
		if local:
			var source=c.panel_body.get_node_or_null("PhoneVideo") if library else c.optical_archive
			if not is_instance_valid(source): return
			var frame=source.displayed(key)
			if frame.get("beat","")!=f.event or absf(frame.total-at)>.000001: return
			boxes=frame.targets
			if not boxes.has(subject): return
	match f.event:
		"D4-01":
			if key!="entry" or not w.group_visit.owns_actor(subject) or not f.done.has("ask") or f.done.has("camera"): return
			var rows=f.world.group_visit.frames
			if rows.size()<3 or at<float(rows[0].at)-.000001: return
			if live or local:
				if boxes.size()!=3: return
			elif not w.group_visit.all_phase("waiting"): return
			w.finish_task("D4-01","camera",{"id":id,"online":c.game.players.keys(),"station":"phone","all_here":false,"token":c.member_tokens.get(id,"")})
		"D4-03":
			if not w.intrusion.owns_actor(subject): return
			if key=="garage":
				# A click can still catch someone just inside, even if the
				# automatic crossing sample or the JPEG missed that step.
				if actor.has("entered_at"):
					if Evidence.inside(f.world.intrusion,actor,at):
						w.intrusion.confirm_entry(id,true)
				elif not live and not f.world.actors.values().any(func(a):return a.has("entered_at")):
					# Pre-marker saves only have a shared crossing interval.
					w.intrusion.viewed(id,"archive:"+stamp,key)
			elif key.begins_with("room") and subject=="intruder_"+key.trim_prefix("room"):
				if live: w.intrusion.viewed(id,"watch",key)
				else: w.intrusion.recorded_room(key,at)
		"D4-04":
			if key!="yard" or not w.intrusion.owns_actor(subject) or not f.done.has("handoff") or f.done.has("outside"): return
			if not actor.get("crossed_exit",false) or (not live and not Evidence.exited(actor,at)): return
			var seen=f.world.lure.outside_seen
			if subject not in seen:
				seen.append(subject)
				w.commit()

func installing() -> bool:
	var f=c.public.five_day
	return f.event=="D4-02" and f.get("done",{}).has("pickup")

func available(key: String) -> bool:
	if key=="five_camera_console": return installing() or c.public.cameras.keys().any(func(site):return mounts.has(site))
	var site=key.trim_prefix("camera_")
	return c.public.cameras.has(site) or (installing() and site in required())

func sync_sites():
	calls.sync(c.public)
	# Dormant sockets must not steal the ray from a light, door or parcel.
	var active=c.public.get("cameras",{}).keys().filter(func(site):return mounts.has(site))
	var fitting=installing()
	var picture: Texture2D
	if fitting:
		var sites=required()
		# Only the commissioning step previews the garage. A later story
		# observation must always use the player's own monitor session.
		if sites.all(func(site):return c.public.cameras.has(site)): picture=Monitor.garage_sample(c)
		active.append_array(sites)
	var pin=c.handbook.tracked_place if not active.is_empty() and c.handbook else ""
	if active==active_sites and pin==last_pin:
		if not is_instance_valid(monitor) or monitor.picture()==picture: return
	last_pin=pin
	active_sites=active
	for site in mounts:
		var target=c.targets.get("camera_"+site)
		if target is Area3D: target.collision_layer=4 if site in active else 0
		if rings.has(site): rings[site].visible=site in active and not c.public.cameras.has(site)
	var console=c.targets.get("five_camera_console")
	if console is Area3D:
		console.collision_layer=0 if active.is_empty() else 4
		console.visible=not active.is_empty()
		if console.visible:
			if not is_instance_valid(monitor):
				monitor=Monitor.new()
				monitor.mount_on(console)
			monitor.show_channels(coverage(),fitting,picture)
		elif is_instance_valid(monitor):
			monitor.set_picture(null)

func coverage() -> Array:
	var result=[]
	for key in required():
		var installed=c.public.cameras.has(key)
		var marked=not installed and c.handbook.tracked_place=="camera_"+key
		result.append([key,Posts.NAMES[key],installed,marked])
	return result

static func live_channel(c) -> String:
	if c.modal_key!="handbook" or not c.panel.visible or c.handbook.page!="monitor" or not is_instance_valid(c.camera_feed) or not c.camera_feed.is_visible_in_tree(): return ""
	if is_instance_valid(c.optical_archive) and c.optical_archive.selected>=0: return ""
	var view=c.optical_views.get(c.channel)
	if not is_instance_valid(view) or view.render_target_update_mode!=SubViewport.UPDATE_ALWAYS or c.camera_feed.texture!=view.get_texture(): return ""
	if not c.public.cameras.has(c.channel) or not Household.camera_online(c.public,c.channel) or not c.handbook.phone.device_online("monitor"): return ""
	return c.channel

# Shared by the live overlay and the recorder at exposure time. Never
# reconstruct historical boxes from actors' current positions.
func targets(f: Dictionary,key: String) -> Dictionary:
	var boxes={}
	var actors=f.get("world",{}).get("actors",{})
	if key.is_empty() or actors.is_empty() or not w: return boxes
	if key.begins_with("room") and (f.event=="D4-03" or (f.event=="D4-04" and not f.done.has("fixed"))):
		var room=w.intrusion.room_box(f,key)
		if room.has_area(): boxes["intruder_"+key.trim_prefix("room")]=room
		return boxes
	var subjects=[]
	if f.event=="D4-01" and key=="entry":
		subjects=["group_0","group_1","group_2"]
	elif f.event in ["D4-03","D4-04"] and (key in ["yard","garage"] or key.begins_with("room")):
		for actor in actors:
			if w.intrusion.owns_actor(actor): subjects.append(actor)
	elif f.event=="D5-04" and key in ["entry","yard"]:
		subjects=["siege_0" if key=="entry" else "well_watcher"]
	for subject in subjects:
		if actors.get(subject,{}).get("phase","left")=="left": continue
		var box=Evidence.visitor_box(c.optical_views.get(key),w.actors.get(subject))
		if box.has_area(): boxes[subject]=box
	return boxes

func observe_visuals():
	sync_sites()
	flow.present(c)
	var f=c.public.five_day
	var key=live_channel(c)
	var frame={}
	if c.modal_key=="handbook" and c.handbook.page=="monitor" and is_instance_valid(c.optical_archive):
		frame=c.optical_archive.displayed(c.channel)
	var boxes=targets(f,key) if frame.is_empty() else frame.get("targets",{})
	var known=[]
	if frame.get("beat",f.event)==f.event:
		if f.event=="D4-01" and f.done.has("camera"): known=boxes.keys()
		elif f.event=="D4-03" and c.channel=="garage" and f.done.has("record"):
			for subject in boxes:
				if Evidence.inside(f.world.intrusion,f.world.actors.get(subject,{}),frame.get("total",c.public.total_time)): known.append(subject)
		elif f.event=="D4-04" and c.channel=="yard":
			for subject in f.world.get("lure",{}).get("outside_seen",[]):
				if frame.is_empty() or Evidence.exited(f.world.actors.get(subject,{}),frame.total): known.append(subject)
		elif f.event in ["D4-03","D4-04"] and c.channel in f.world.get("intrusion",{}).get("viewed",[]):
			known=["intruder_"+c.channel.trim_prefix("room")]
	if is_instance_valid(c.switchboard): c.switchboard.track_visitors(c.channel,boxes,known,frame.get("image"))
	if c.channel=="garage" and Shift.needs_record(f) and not frame.is_empty():
		if archive_at!=frame.total and Evidence.entry_sample(f.world.intrusion,frame.total):
			archive_at=frame.total
			c.request("five_view","archive:"+String.num(archive_at,9),"garage")
	else: archive_at=-1.
	# Only the live viewport sends continuing observations. Lure and refuge
	# have separate empty-route checks; a green target never counts as clear.
	if f.event not in ["D4-02","D4-03"]: watch_key=""; return
	if key not in mounts: key=""
	var action="watch"
	if f.event=="D4-03":
		# Keep the relay alive on an empty landing. The very first sighting
		# changes the action and is sent without waiting for the next pulse.
		if key.begins_with("room") and (not f.done.has("record") or boxes.is_empty() or not known.is_empty()): action="pulse"
	if key!=watch_key and not watch_key.is_empty():
		var previous=watch_key
		watch_key=""; c.request("five_view","stop",previous)
	if key.is_empty(): return
	var now=float(c.public.total_time)
	if watch_key==key and watch_action==action and now-watch_at<.22 and now>=watch_at: return
	watch_key=key; watch_action=action; watch_at=now; c.request("five_view",action,key)

func monitor_controls(toolbar: Container=null):
	if c.public.five_day.event=="D4-01" and c.channel=="entry" and toolbar!=null:
		c.switchboard.hint.text="三人同框时，单击任一人影框。"
		return
	if c.public.five_day.event=="D5-04":
		w.refuge.controls(toolbar)
		return
	if c.public.five_day.event=="D4-04": w.lure.controls(toolbar); return
	var state=c.public.five_day.world.get("preparation",{})
	if toolbar==null and state.get("backup_connected",false):
		var remaining=float(state.get("backup_seconds",0))/maxf(.001,backup_load(state))
		c.paragraph("备用电源 · 监控与手机充电座 · 约%d分%d秒"%[int(remaining)/60,int(remaining)%60])
	if c.public.five_day.event=="D4-03":
		if toolbar!=null and Shift.needs_record(c.public.five_day): return
		if c.channel.begins_with("room"):
			if toolbar!=null: c.switchboard.hint.text="看门外的人影，别开门。"
			else: c.paragraph("接入时机身状态灯会亮。看看每间住人的卧室门外。")
		return
	if c.channel not in SITES or c.public.five_day.event!="D4-02": return
	if toolbar!=null: c.switchboard.hint.text="车库已检查，其他摄像头会自动检测。" if "garage" in state.get("viewed",[]) else "看车库出口的画面，保持 1.5 秒。"
	else: c.paragraph("检查门前与通道。镜头看不到墙后。")
	c.request("five_view","start",c.channel)

func guard(task: String) -> String:
	var s=c.model.data.five_day.world.preparation
	if task=="power" and (not c.model.data.five_day.items.get("portable_power",false) or not c.model.data.five_day.branches.get("backup_charged",false)): return "请先取回并充好第二天登记的便携应急电源。"
	if task=="cameras":
		for key in required():
			if not c.model.data.cameras.has(key): return "还需安装"+str(SITES[key][3])+"摄像头。到现场安装位按 E。"
			var why=installation_guard(key)
			if not why.is_empty(): return why
		# View confirmation belongs after connecting backup; otherwise a
		# pre-existing blackout would deadlock cameras -> power prerequisites.
	if task in ["cache","rest"]:
		if not s.get("backup_connected",false): return "请先将便携电源接回监控备用线路。"
		var needed=180*monitor_load(s,c.model.data.cameras.size())
		var remaining=float(s.get("backup_seconds",0))
		if remaining<needed: return "监控电量不足三分钟。带一节电池到厨房，对准备用电源按左键补电。"
		if s.get("priority","")=="lens" and remaining<needed+preload("res://scripts/campaign/house_priority.gd").RECORD_COST:
			return "加强监控后电量不足三分钟。对准厨房备用电源，用电池按左键补电或按 R 取消加强。"
		var relay=Shift.guard(c)
		if not relay.is_empty(): return relay
		for key in required():
			if not c.model.data.cameras.has(key): return "还缺"+str(SITES[key][3])+"的镜头。"
			var why=installation_guard(key)
			if not why.is_empty(): return why
			if not preload("res://scripts/campaign/household_tasks.gd").camera_online(c.model.data,key): return str(SITES[key][3])+"摄像头已离线。请检查机位和备用供电。"
		if "garage" not in s.get("viewed",[]): return "打开车库出口的监控，看满 1.5 秒。其他摄像头会自动检测。"
		if not preload("res://scripts/campaign/household_tasks.gd").cameras_online(c.model.data): return "监控供电已经耗尽。到厨房物资台按左键，用备用电池恢复监控专用电源。"
	return ""

func installation_guard(key: String) -> String:
	# Runtime housings and lenses are rebuilt from old saves by update_cameras.
	# Stock or a saved dictionary entry alone is not an installed optical device.
	var target=c.targets.get("camera_"+key)
	var housing=c.cameras.get(key)
	var viewport=c.optical_views.get(key)
	if not is_instance_valid(target) or not is_instance_valid(housing) or not is_instance_valid(viewport): return str(SITES[key][3])+"摄像头还没装好，请检查安装座。"
	if housing.global_position.distance_to(target.global_position)>.15: return str(SITES[key][3])+"摄像头没有固定在安装位。"
	var lens=viewport.get_node_or_null("OpticalCamera") as Camera3D
	if not is_instance_valid(lens): return str(SITES[key][3])+"摄像头没有画面，请检查镜头。"
	var at=preload("res://scripts/campaign/camera_mount.gd").lens_position(housing)
	var direction=(c.ORIGIN+SITES[key][1]-lens.global_position).normalized()
	if lens.global_position.distance_to(at)>.06 or (-lens.global_basis.z).dot(direction)<.98: return str(SITES[key][3])+"摄像头朝向未覆盖门前与通道。"
	if not c.model.data.cameras[key].get("online",true): return str(SITES[key][3])+"摄像头已离线。请检查机位。"
	return ""

func recharge(id: int):
	var p=c.game.players.get(id); var s=c.model.data.five_day.world.get("preparation",{})
	if not s.get("backup_connected",false) or not is_instance_valid(p) or p.downed or not c.Reach.accessible(p,c.targets.pantry): return
	if not w.preparation.low_backup(s): c.send_message(id,"备用供电充足，保留电池。"); return
	if not c.model.spend("battery"): c.send_message(id,"没有备用电池。白天仍可在便利店补购。"); return
	s.backup_seconds=minf(1200,float(s.get("backup_seconds",0))+600); w.commit(); c.send_message(id,"已用一节备用电池补充电量。")

# D2's hand-carried source stays on the granite after it is plugged in
# on D4. Use the real model, its original feet and live charge display.
func display_source(s: Dictionary):
	var on=s.get("backup_connected",false)
	if not on:
		if is_instance_valid(power_unit): power_unit.hide()
		return
	if not is_instance_valid(power_unit):
		power_unit=w.Assets.instantiate("portable_power")
		power_unit.name="KitchenCircuit"
		w.root.add_child(power_unit)
		var house=c.map.get_node("Buildings/A02")
		power_unit.global_transform=house.global_transform*Transform3D(Basis(Vector3.UP,PI/2),Vector3(5.23,1.481,-5.614))
		var b=preload("res://scripts/campaign/casting_surface.gd").new()
		var socket=Vector3(.081,.078,-.13)
		var cord=Color("474846")
		b.rod(socket,socket-Vector3.BACK*.051,.025,Color.WHITE,b.RUBBER,20)
		b.rod(socket-Vector3.BACK*.023,socket-Vector3.BACK*.033,.026,Color.WHITE,b.ORANGE,20)
		b.tube([Vector3(.081,.078,-.174),Vector3(.081,.075,-.196),Vector3(.084,.064,-.213),Vector3(.099,.039,-.225),Vector3(.126,.019,-.23),Vector3(.151,.014,-.224),Vector3(.182,.011,-.206),Vector3(.206,.007,-.163),Vector3(.225,.007,-.103),Vector3(.231,.007,-.047),Vector3(.23,.007,.041),Vector3(.223,.007,.186),Vector3(.218,.007,.5),Vector3(.22,.014,.54),Vector3(.22,.048,.567),Vector3(.22,.21,.567)],.0066,cord,b.RUBBER)
		b.soft(Vector3(.22,.2,.581),Vector3(.086,.132,.046),.016,b.IVORY,b.PAINT)
		b.mount(power_unit,"PatchLead",c.home_lighting.LAYER)
		for node in power_unit.find_children("*","MeshInstance3D",true,false): node.layers=c.home_lighting.LAYER
	if not power_unit.visible: power_unit.show()
	var previous=power_unit.get_meta("meter",-1)
	preload("res://scripts/campaign/five_day_charge_panel.gd").readout(power_unit,c.public)
	if previous>=0 and power_unit.get_meta("meter")>previous+1:
		c.game.sound.spatial("switch",power_unit.global_position,-14.)

func connect_power():
	var f=c.model.data.five_day; var s=f.world.preparation
	if not s.get("backup_connected",false):
		s["backup_connected"]=true; s["backup_seconds"]=float(s.get("backup_seconds",1200.0))
		c.model.record_activity("备用供电","监控和各处充电座已接上备用电源。电量不足时，带一节电池到厨房物资台按左键补电。",0)

static func monitor_load(s: Dictionary,count: int) -> float:
	return .3+count*(.06 if s.get("watch",{}).has("D4-02") else .08)

func backup_load(s: Dictionary) -> float:
	var load=monitor_load(s,c.public.cameras.size()) if not s.get("care_camera_paused",false) else 0.0
	for aircraft in c.public.get("physical_items",{}).get("airlift",{}).values():
		if aircraft.get("phase")=="docked" and aircraft.unit.charge<100.: load+=.2
	for phone in c.phone_power.peers.values():
		if str(phone.get("source","")).begins_with("charger_"): load+=.08
	return load

func tick(delta: float):
	var f=c.model.data.five_day; var s=f.world.get("preparation",{})
	shift.tick(w)
	if s.get("backup_connected",false) and not c.phone_power.mains(c.model.data):
		s["backup_seconds"]=maxf(0,float(s.get("backup_seconds",0))-delta*backup_load(s))
	if f.event!="D4-02": return
	if f.done.has("cameras") and not guard("cameras").is_empty(): f.done.erase("cameras")
	# Keep a single outstanding supplement. Another arrival may enlarge it;
	# a departure or a recovered camera can cancel it without a second parcel.
	if not f.has("local_order"): return
	var count=required().size()
	if s.get("ordered_cameras",0)!=count:
		s["ordered_cameras"]=count
		f.local_order["camera_count"]=count
	if not s.get("stock_received",false) and not s.has("supplement"): return
	var missing=maxi(0,count-w.preparation.owned_cameras())
	if missing==int(s.get("supplement",0)): return
	if missing>0:
		f.done.erase("pickup"); f.local_order.status="reserved"; s.stock_received=false
		s["supplement"]=missing
		f.local_order["description"]="联防机位 · 补领摄像头 ×"+str(missing)
		for id in c.game.players:
			c.send_message(id,"联防需要 %d 台镜头。驿站已留好缺的 %d 台。"%[count,missing])
	else:
		s.erase("supplement"); f.local_order.status="received"; s.stock_received=true
		f.done.pickup=true; f.local_order["description"]="联防机位 · 设备已领齐"

func hint(key: String) -> String:
	if key=="five_camera_console":
		if not available(key): return ""
		var missing=required().any(func(site):return not c.public.cameras.has(site))
		var commands="[ 左键 ] 标记下一处" if missing and installing() else ""
		if not c.public.cameras.is_empty(): commands+="  [ R ] 查看监控"
		return commands.strip_edges()
	if not key.begins_with("camera_"): return ""
	var site=key.trim_prefix("camera_")
	if c.public.cameras.has(site):
		var text="[ R ] 查看监控"
		if Calls.removable(site,mounts): text+="  [ E ] 拆回摄像头"
		if Calls.service(c.public,w.preparation.cells()): text+="  [ 左键 ] 换电池"
		return text
	if not Calls.refit(c.public,site) and (not mounts.has(site) or not available(key)): return ""
	c.camera_install.c=c
	return c.camera_install.offer()

func operate(station: String,code: int) -> bool:
	var site=station.trim_prefix("camera_")
	if not c.public.cameras.has(site):
		if code!=KEY_E or hint(station).is_empty(): return false
		c.camera_install.c=c; c.camera_install.begin(station); return true
	if code==KEY_R:
		c.channel=site; c.handbook.open("monitor"); return true
	if code==KEY_E:
		if Calls.removable(site,mounts): c.request("remove",site,station)
		return true
	if code==MOUSE_BUTTON_LEFT and Calls.service(c.public,w.preparation.cells()):
		c.request("camera_battery",site,station); return true
	return false

# The console is a switchboard, not a registration step. Once camera
# work is selected, guide the player directly to a vacant physical socket.
static func nearest(at: Vector3,approaches: Dictionary,last: String) -> String:
	var best=""
	var cost=INF
	for key in approaches:
		var destination: Vector3=approaches[key]
		var score=at.distance_to(destination)+absf(at.y-destination.y)*4.
		if key==last: score-=2.
		if score<cost: best=key; cost=score
	return best

func socket() -> String:
	if not installing() or not is_instance_valid(c.game.local_player): return ""
	var points={}
	for site in required():
		var key="camera_"+site
		var target=c.targets.get(key)
		if c.public.cameras.has(site) or not is_instance_valid(target): continue
		points[key]=target.get_parent().to_global(target.get_meta("approach"))
	suggested=nearest(c.game.local_player.global_position,points,suggested)
	return suggested

func guided_key() -> String:
	if not installing() or c.handbook.map_route_mode=="pin": return ""
	var key=c.handbook.destination()
	if not key.begins_with("camera_"): return ""
	var site=key.trim_prefix("camera_")
	return key if site in required() and not c.public.cameras.has(site) else ""

func marked_goal() -> String:
	var key=guided_key()
	if key.is_empty(): return ""
	var site=key.trim_prefix("camera_")
	var player=c.game.local_player
	var target=c.targets[key]
	var delta=target.get_parent().to_global(target.get_meta("approach"))-player.global_position
	if absf(delta.y)<1. and Vector2(delta.x,delta.z).length()<1.85:
		if c.presentation_aim()==key: return "安装镜头 · "+str(SITES[site][3])
		if site in Posts.STREET: return "抬头找黄圈 · "+Posts.LABELS[site]
		return "抬头找墙上的黄圈" if site=="yard" else "抬头找天花板上的黄圈"
	return "装镜头 · "+str(SITES[site][3])

func marked_progress() -> Dictionary:
	var goal=guided_key()
	if goal.is_empty(): return {}
	var sites=required()
	var count=0
	var jobs=[]
	for site in sites:
		var fitted=int(c.public.cameras.has(site))
		count+=fitted
		jobs.append(["lens",site,fitted,1,goal=="camera_"+site])
	return {"text":"已装镜头 %d / %d"%[count,sites.size()],"fraction":float(count)/sites.size(),"bars":[[count,sites.size()]],"jobs":jobs}

func mark_next():
	var missing=required().filter(func(site):return not c.public.cameras.has(site))
	if missing.is_empty(): return
	var index=missing.find(c.handbook.tracked_place.trim_prefix("camera_"))
	mark_site(missing[(index+1)%missing.size()])

func mark_site(key: String) -> bool:
	if not installing() or key not in required() or c.public.cameras.has(key): return false
	c.handbook.tracked_event=""
	c.handbook.map_route_mode="task"
	c.handbook.tracked_place="camera_"+key
	return true
