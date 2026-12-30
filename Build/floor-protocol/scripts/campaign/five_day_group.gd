extends RefCounted
const Evidence=preload("res://scripts/campaign/optical_evidence.gd")
const Space=preload("res://scripts/campaign/campaign_space.gd")
## Day-four visitors and a small, host-recorded optical clip. Saved JPEG frames
## are actual rendered images, never a reconstruction of inferred identities.
# Move the bracket with the campaign camera. The former spot was in
# the projecting bay window. Seat the full 216 mm disk above the lintel,
# out of the sweep of the open leaf and the corner of the window.
var CAMERA_AT:
	get: return Space.point(c,"A02",Vector3(-12.86,3.312,-18.91))
var CAMERA_LOOK:
	get: return Space.point(c,"A02",Vector3(-17,1.0,-12.8))
var _world: WeakRef
var w:
	get: return _world.get_ref() if _world else null
	set(value): _world=weakref(value)
var c
var original_camera={}
var capture_pending=false
var generation=0
var replay_index=0
var replay_age=0.0
var replay_started=false
var replay_submitted=false
var replay_retry_clock=0.0
var replay_station="computer"
var replay_sessions={}
var replay_deck
var replay_feed: TextureRect
var replay_caption: Label
var textures=[]
var privacy_screen: Node3D
var privacy_leaf: Node3D
var privacy_upper: MeshInstance3D
var privacy_leaf_y=0.0
var privacy_roll_top=0.0
enum StreetLeg { ARRIVAL, DRIVEWAY, FOOTPATH }
var street_stalls={}
var street_detours={}

func setup(world):
	w=world; c=w.c; generation+=1
	var target=c.targets.get("camera_entry")
	if is_instance_valid(target):
		original_camera={"transform":target.transform,"approach":target.get_meta("approach",target.position),"normal":target.get_meta("surface_normal",Vector3.DOWN)}
		target.global_position=c.ORIGIN+CAMERA_AT
		target.set_meta("approach",target.get_parent().to_local(c.ORIGIN+Space.point(c,"A02",Vector3(-12.86,.4587,-17.43))))
		target.set_meta("surface_normal",Vector3.BACK)
		var base=target.get_parent().get_node_or_null("CameraSocket_foyer")
		if is_instance_valid(base):
			original_camera["base"]=base.transform
			base.global_position=target.global_position
			c.CameraMount.orient(base,base.get_child(0),c.ORIGIN+CAMERA_LOOK,Vector3.BACK)

func restore():
	street_stalls.clear(); street_detours.clear()
	generation+=1; capture_pending=false; textures=[]; replay_feed=null; replay_caption=null; replay_sessions.clear()
	if c and not original_camera.is_empty() and is_instance_valid(c.targets.get("camera_entry")):
		var target=c.targets.camera_entry; target.transform=original_camera.transform; target.set_meta("approach",original_camera.approach); target.set_meta("surface_normal",original_camera.normal)
		if original_camera.has("base"):
			var base=target.get_parent().get_node_or_null("CameraSocket_foyer")
			if is_instance_valid(base):base.transform=original_camera.base
	original_camera={}; privacy_screen=null; privacy_leaf=null; privacy_upper=null

func initialize(event: String):
	street_stalls.clear(); street_detours.clear()
	if event!="D4-01": return
	var f=c.model.data.five_day
	# The previous night's trip to the bin is not an invitation.
	if c.model.flag("home_door_open"): w.set_door("home_door",false)
	f.world["group_visit"]={"age":0.0,"frames":[],"next_frame":0.0,"slit":false,"slit_progress":0.0,"departure":false}
	for i in 3:
		w.spawn_actor("group_"+str(i),[2,0,1][i],Space.point(c,"A02",Vector3(-22+i*.7,.2,-13+i*.3)),"arriving")
		f.world.actors["group_"+str(i)]["leg"]=0

func owns_actor(key: String) -> bool: return key.begins_with("group_")
func members() -> Array:
	return c.model.data.five_day.world.actors.keys().filter(func(key): return owns_actor(str(key)))
# Story bodies collide with the house, not each other. Queue behind a
# nearer visitor at the threshold, but let a clear flank advance normally.
func crowded(body,target) -> bool:
	var to=target.global_position-body.global_position
	to.y=0
	if to.length_squared()>9. or to.length_squared()<.01: return false
	for key in members():
		var other=w.actors.get(key)
		if not is_instance_valid(other) or body==other: continue
		if not c.model.data.five_day.world.actors[key].chasing: continue
		var gap=other.global_position-body.global_position
		if absf(gap.y)>.65: continue
		gap.y=0
		if gap.length_squared()>.66*.66 or (to-gap).length_squared()>=to.length_squared(): continue
		if gap.dot(to.normalized())>.06: return true
	return false

func all_phase(phase: String) -> bool:
	return members().size()==3 and members().all(func(key): return c.model.data.five_day.world.actors[key].phase==phase)

func guard(event: String,task: String,_who: Dictionary) -> String:
	if event!="D4-01": return ""
	var s=c.model.data.five_day.world.group_visit
	if task in ["ask","open","reject"] and not all_phase("waiting"): return "有人往这边走，脚步声越来越近了。"
	if task=="camera" and s.frames.size()<3: return "门前摄像头正在保存来路影像，请稍后在电脑回看。"
	if task=="escape" and members().any(func(key): return c.model.data.five_day.world.actors[key].chasing or c.model.data.five_day.world.actors[key].has("door_hunt")): return "被盯上的人要各自躲好十秒。"
	if task=="slit" and (not s.slit or not all_phase("left")):
		return "按住 E 合上侧窗观察缝。" if not s.slit else "观察缝已合上，可以松开 E；等三人沿小路离开后再出门。"
	return ""

func effect(event: String,task: String,who: Dictionary):
	if event!="D4-01": return
	var f=c.model.data.five_day
	match task:
		"reject":
			f.world.actors.group_0.phase="persuading"; f.world.actors.group_0.until=float(c.model.data.total_time)+2
			f.world.actors.group_1.phase="pen_stopped"; f.world.actors.group_1.until=float(c.model.data.total_time)+3
			f.world.actors.group_2.phase="side_look"
		"open":
			# Take the two flanks first. With one or two targets the
			# visitor already in the middle can walk straight through.
			w.Hunt.admit(w,["group_0","group_2","group_1"],int(who.id))
		"escape":
			for key in members(): f.world.actors[key].chasing=false; f.world.actors[key].phase="leaving"
		"slit": f.world.group_visit.departure=true

func claim_work(event: String,task: String,who: Dictionary):
	# A released or unreachable worker must not retain the only work slot.
	# Keep the same hold and physical assembly; final effects still spend once.
	if event!="D4-01" or not (task=="slit") or not w: return
	var f=c.model.data.five_day; var hold=f.holds.get(task,{}); var id=int(who.get("id",0))
	var job=w.Rules.find_task(c.model.data,task)
	if f.event!=event or f.failed or job.is_empty() or not w.Rules.available(c.model.data,job): return
	var station=str(job.station)
	if id<=0 or who.get("station","")!=station or w.request_context(id,station).is_empty(): return
	var primary=int(hold.get("actor",0))
	if primary<=0 or primary==id: return
	var input=w.inputs.get(primary,{})
	var live=input.get("event","")==event and input.get("task","")==task and input.get("held",false) and float(c.model.data.total_time)-float(input.get("at",-1))<=.3
	if live and not w.request_context(primary,station).is_empty(): return
	hold.actor=id; w.inputs.erase(primary)

func inputs(delta: float,held: Dictionary):
	if c.model.data.five_day.event!="D4-01": return
	if held.values().any(func(who): return who.task=="slit"):
		var s=c.model.data.five_day.world.group_visit
		s.slit_progress=minf(1,float(s.slit_progress)+delta/1.5); s.slit=float(s.slit_progress)>=1
		# Existing emergency board assembly closes the remaining viewing opening.
		if not c.model.data.five_day.world.has("window"): c.model.data.five_day.world["window"]={}
		c.model.data.five_day.world.window["boarded"]=true

func waiting_point(index: int) -> Vector3:
	# The hinge-side visitor stands beyond the end of the swinging leaf.
	return c.Layout.home_point(c,"Visitor")+Vector3([.44,0.0,-.56][index],0,[.52,-.06,.34][index])

# Extra and recalled vehicles can occupy the footpath itself. The baked
# street path cannot see them. Probe the next half metre before contact so
# a low board is not treated as a stair. Keep the stall retry for old saves.
func walk_street(key: String,body,goal: Vector3,delta: float,leg: StreetLeg=StreetLeg.ARRIVAL):
	# A resumed visitor may be beside the first board, facing another one.
	# Keep the initial walk parallel to the driveway. A detour is keyed to
	# the stable exit, not the changing x position as we round a corner.
	var ahead=goal
	if leg==StreetLeg.DRIVEWAY: ahead.x=body.global_position.x
	var lane=street_detours.get(key,{})
	if not lane.is_empty():
		var chassis=lane.chassis.get_ref()
		if not is_instance_valid(chassis) or chassis.global_transform!=lane.pose or lane.goal!=goal:
			street_detours.erase(key)
		else:
			while not lane.points.is_empty() and body.near(lane.points[0],.02): lane.points.pop_front()
			if lane.points.is_empty(): street_detours.erase(key)
	if not street_detours.has(key):
		avoid_vehicle(key,body,goal,ahead,true)
	if street_detours.has(key):
		body.move_direct(street_detours[key].points[0],delta,.005)
	elif leg==StreetLeg.ARRIVAL: body.travel(c,goal,delta)
	else:
		# On refusal the first baked westbound corner is back inside the
		# driveway. Steering to it crosses the porch boundary every other
		# tick. Follow the open footpath with the same swept movement and
		# keep the parked-vehicle detours below for both outbound legs.
		body.move_direct(ahead,delta)
	if body.moving or body.near(goal,.35):
		street_stalls.erase(key)
		return
	street_stalls[key]=float(street_stalls.get(key,0.))+delta
	if street_stalls[key]<.30: return
	street_stalls.erase(key); street_detours.erase(key)
	avoid_vehicle(key,body,goal,ahead,false)

func avoid_vehicle(key: String,body,goal: Vector3,ahead: Vector3,approaching: bool):
	var at=body.global_position
	if absf(at.y-goal.y)>.35: return
	var rejoin=at+(ahead-at).limit_length(4.)
	var probe=at+(ahead-at).limit_length(.50) if approaching else rejoin
	for vehicle in c.rides.vehicles.values():
		var chassis=vehicle.body
		if not is_instance_valid(chassis) or chassis.global_position.distance_squared_to(at)>4.: continue
		# The existing door solver uses the actual rotated box, swept actor
		# capsule and continuous ground, including a way out of initial contact.
		if w.leaf_clearance_segment(body,at,probe,chassis): continue
		var points=w.chase_door_route(body,rejoin,chassis)
		if points.size()<2: continue
		street_detours[key]={"chassis":weakref(chassis),"pose":chassis.global_transform,"goal":goal,"points":points}
		return

func move(key: String,body: CharacterBody3D,state: Dictionary,delta: float):
	var index=int(key.trim_prefix("group_")); var visitor=c.Layout.home_point(c,"Visitor")
	# The original arrival lanes take each actor through the porch step and
	# posts. Only fan out on the supported slab beyond those original landings.
	var landing=visitor+Vector3([.1,0,-.1][index],0,[1.8,0,.9][index])
	var waiting=waiting_point(index)
	var path=c.ORIGIN+Space.point(c,"A02",Vector3(-13+(index-1)*.65,.2,-13.8))
	# The long curb probe may step 32 cm onto a parked board in one
	# frame on legacy streets. Both layouts need the swept 1.5 m/s gait.
	body.travel_speed=1.5; body.max_step=.38; body.precise_steps=true; body.moving=false
	match str(state.phase):
		"arriving":
			var leg=int(state.leg)
			var goal=path if leg==0 else landing if leg==1 else waiting
			if leg==0: walk_street(key,body,goal,delta)
			else: body.move_direct(goal,delta)
			if (body.global_position.distance_to(goal)<.35 if leg<2 else body.near(goal,.10)):
				if leg==0: street_stalls.erase(key); street_detours.erase(key)
				if leg<2: state.leg=leg+1
				else: state.phase="waiting"
		"waiting":
			# Saved waiting actors use their normal swept motion on resume.
			# Persuasion, departure, and the open-door chase never enter here.
			if not body.near(waiting,.10): body.move_direct(waiting,delta)
			else:
				var door=c.Layout.home_point(c,"Peephole")-body.global_position
				body.rotation.y=atan2(door.x,door.z)
		"persuading","pen_stopped":
			if state.phase=="persuading": body.play_action("interact",.8)
			if float(c.model.data.total_time)>=float(state.until): state.phase="leaving"
		"side_look":
			var window=c.targets.five_side_window.global_position-body.global_position
			body.rotation.y=rotate_toward(body.rotation.y,atan2(window.x,window.z),delta*1.65)
			if c.model.data.five_day.world.group_visit.slit: state.phase="leaving"
		"leaving":
			# The baked diagonal cuts through the parked patrol vehicles. On
			# refusal retrace the porch step and turn west only on the footpath.
			var at=body.global_position
			var refused=c.model.data.five_day.done.has("reject")
			var before_path=refused and at.z<path.z-.45
			var driveway=before_path and at.x<visitor.x-1.2
			if before_path and not driveway and not street_detours.has(key):
				if at.z<landing.z-.10: path=landing
				body.move_direct(path,delta)
				return
			var goal=c.ORIGIN+Space.point(c,"A02",Vector3(-22+(index-1)*.65,.2,-13+index*.4))
			if refused: walk_street(key,body,goal,delta,StreetLeg.DRIVEWAY if driveway else StreetLeg.FOOTPATH)
			else: body.travel(c,goal,delta)
			if body.global_position.distance_to(goal)<.55:
				street_stalls.erase(key); street_detours.erase(key)
				state.phase="left"

func tick(delta: float):
	var f=c.model.data.five_day
	if f.event!="D4-01": return
	var s=f.world.group_visit; s.age=float(s.age)+delta
	if not capture_pending and s.frames.size()<6 and float(s.age)>=float(s.next_frame) and not all_phase("left") and DisplayServer.get_name()!="headless":
		c.update_cameras()
		# The day-two camera's own battery preserves this short recording even
		# when household monitoring power is exhausted. No mains refill occurs.
		if c.optical_views.has("entry") and float(c.model.data.cameras.get("entry",{}).get("battery",0))>0:
			s.next_frame=float(s.age)+1.3; capture_frame(generation)
	if s.frames.size()<6 and c.model.data.cameras.has("entry"):
		c.model.data.cameras.entry.battery=maxf(0,float(c.model.data.cameras.entry.battery)-delta)

func capture_frame(version: int):
	capture_pending=true
	var view=c.optical_views.entry; view.render_target_update_mode=SubViewport.UPDATE_ONCE
	await RenderingServer.frame_post_draw
	if version!=generation or not is_instance_valid(view) or not w: return
	capture_pending=false
	var f=c.model.data.five_day
	if f.event!="D4-01": return
	var frame=view.get_texture().get_image()
	if frame==null or frame.is_empty(): return
	frame.resize(384,216)
	var boxes=[]
	var points=Evidence.project(view,w.actors,members(),boxes)
	f.world.group_visit.frames.append({"at":float(c.model.data.total_time),"subjects":points,"boxes":boxes,"jpeg":Marshalls.raw_to_base64(frame.save_jpg_to_buffer(.72))})
	w.commit()

func open_replay():
	c.open_panel("five_group_replay")

func panel(key: String) -> bool:
	if key!="five_group_replay": return false
	# Keep the street conversation below the screen in its own subtitle lane.
	replay_deck=preload("res://scripts/campaign/optical_clip.gd").new()
	replay_deck.build(c,true)
	replay_deck.matched.connect(mark_pair)
	replay_deck.identified.connect(identify_person)
	var close=replay_deck.action(KEY_ESCAPE,"Esc","关闭",c.close_panel)
	close.name="GroupReplayClose"
	textures=[]; replay_index=0; replay_age=0; replay_submitted=false; replay_started=false; replay_retry_clock=0
	replay_feed=replay_deck.feed; replay_caption=replay_deck.caption
	replay_station="computer" if c.Reach.accessible(c.game.local_player,c.targets.computer) else "phone"
	refresh_replay()
	return true

func mark_pair(pair: String):
	c.request("five_group_confirm","D4-01/camera/"+pair,replay_station)

func identify_person(frame: int,subject: int):
	if not replay_started or replay_submitted or not Evidence.usable(replay_deck.rows[frame],true): return
	c.request("five_group_confirm","D4-01/camera/person:%d:%d"%[frame,subject],replay_station)

func refresh_replay():
	var f=c.public.five_day
	var archive=f.get("world",{}).get("group_visit",{})
	var active=f.event=="D4-01"
	replay_submitted=active and f.done.has("camera")
	# A phone can be opened on the first arriving frame, before the group
	# has even knocked. Keep receiving the rest of this recording in place.
	var frames=archive.get("frames",[])
	if replay_deck.append_frames(frames,textures): replay_age=0
	var eligible=active and f.done.has("ask") and textures.size()>=3
	if eligible and not replay_submitted and not replay_started:
		replay_started=true
		replay_deck.restart()
		c.request("five_group_view","start",replay_station)
	replay_deck.sync(replay_started,not active or replay_submitted,archive.get("pair",[]))

func visuals(delta: float):
	update_privacy_screen()
	var f=c.public.five_day
	if f.event=="D4-01":
		var voice=c.dialogue_audio.current.get("source_key","")
		for i in 3:
			var key="group_"+str(i)
			var body=w.actors.get(key)
			if not is_instance_valid(body) or not f.world.actors.has(key): continue
			if not body.has_meta("group_props"):
				var grip=preload("res://scripts/campaign/witness_grip.gd").new()
				grip.install(body.avatar,i)
				body.set_meta("group_props",grip)
			var witness=body.get_meta("group_props")
			witness.settle(delta,f.world.actors[key],f.done.has("ask"),voice==key)
			if i==1 and is_instance_valid(c.actions.lens) and c.actions.lens.visible:
				c.actions.lens.register=witness.line if f.done.has("ask") and witness.on_porch else null
	if c.modal_key!="five_group_replay" or not c.panel.visible or not is_instance_valid(replay_feed) or not replay_feed.is_visible_in_tree(): return
	replay_deck.advance(delta)
	replay_index=replay_deck.index; replay_age=replay_deck.watched
	refresh_replay()
	if replay_deck.ready_to_mark and not replay_submitted and replay_age>=maxf(6,1.3*textures.size()):
		replay_retry_clock=maxf(0,replay_retry_clock-delta)
		if replay_retry_clock<=0:
			# The host clock advances after visuals; confirmation can arrive later.
			replay_retry_clock=.5
			c.request("five_group_confirm","D4-01/camera",replay_station)

func update_privacy_screen():
	var f=c.public.five_day; var s=f.get("world",{}).get("group_visit",{})
	var installed=f.get("world",{}).get("preparation",{}).get("boarding",{}).get("east",false)
	var active=not s.is_empty() and not installed and (f.event=="D4-01" or f.event=="D4-02" and s.get("slit",false))
	if not active:
		if is_instance_valid(privacy_screen): privacy_screen.hide()
		return
	if not is_instance_valid(privacy_screen): build_privacy_screen()
	privacy_screen.show()
	var edge=privacy_leaf_y+lerpf(.104,-.104,clampf(float(s.get("slit_progress",0)),0,1))
	privacy_leaf.position.y=edge
	privacy_upper.position.y=(privacy_roll_top+edge)*.5
	privacy_upper.scale.y=privacy_roll_top-edge

func build_privacy_screen():
	# Glass_005 is the same complete east living-room opening later used by
	# board_east. The older single-plank overlay was sized to only one pane.
	var pane=w.window.original_pane
	var aperture=c.map.global_transform.affine_inverse()*pane.global_transform*pane.mesh.get_aabb()
	var x=aperture.position.x-.050; var center=aperture.get_center().z
	var from=aperture.position.y-.025; var top=aperture.end.y+.025
	var span=aperture.size.z+.055
	privacy_leaf_y=clampf(w.root.to_local(c.targets.five_side_window.global_position).y,from+.40,top-.40)
	privacy_roll_top=top
	privacy_screen=Node3D.new(); privacy_screen.name="D4EastPrivacyShade"; w.root.add_child(privacy_screen)
	# An inside, double-ended roller shade reads differently from the real
	# later structural boards. Bottom stays drawn; lowering top closes the gap.
	var cloth=StandardMaterial3D.new(); cloth.albedo_color=Color("afaa94"); cloth.roughness=.99
	cloth.albedo_texture=preload("res://huaiyin_v6/assets/house/Fabric.jpg"); cloth.uv1_triplanar=true; cloth.uv1_scale=Vector3(4,4,4)
	var metal=StandardMaterial3D.new(); metal.albedo_color=Color("453f35"); metal.roughness=.55; metal.metallic=.2
	var bottom_edge=privacy_leaf_y-.090
	privacy_piece(privacy_screen,Vector3(x+.015,(from+bottom_edge)*.5,center),Vector3(.012,bottom_edge-from,span),cloth)
	privacy_upper=privacy_piece(privacy_screen,Vector3(x,top,center),Vector3(.012,1,span),cloth)
	for rail_y in [from,top]:
		privacy_piece(privacy_screen,Vector3(x-.009,rail_y,center),Vector3(.070,.067,span+.035),metal)
	privacy_piece(privacy_screen,Vector3(x+.015,bottom_edge,center),Vector3(.034,.028,span),metal)
	for side in [-1,1]:
		privacy_piece(privacy_screen,Vector3(x-.017,(from+top)*.5,center+side*(span*.5-.012)),Vector3(.052,top-from,.039),metal)
	privacy_leaf=Node3D.new(); privacy_leaf.name="MovingShadeEdge"; privacy_screen.add_child(privacy_leaf)
	privacy_leaf.position=Vector3(x,privacy_leaf_y+.104,center)
	privacy_piece(privacy_leaf,Vector3.ZERO,Vector3(.038,.032,span),metal)
	privacy_piece(privacy_leaf,Vector3(-.023,-.010,0),Vector3(.026,.044,.108),metal)

func privacy_piece(parent: Node3D,at: Vector3,dimensions: Vector3,material: Material) -> MeshInstance3D:
	var piece=MeshInstance3D.new(); var mesh=BoxMesh.new(); mesh.size=dimensions
	piece.mesh=mesh; piece.material_override=material; piece.position=at; parent.add_child(piece)
	return piece

func dialogue(task: String) -> String:
	match task:
		"ask": return "工作人员：社区入户检查，旧通告还在这儿。\n邻居：都是一个小区的，我认识他。\n登记员：给谁打电话？我们就是社区来的，后面还有好多家。"
		"callback": return "社区值班员：今天只做室外巡查，没有入户工单。你说的这三个人，不是我们派过去的。"
		"camera": return "还没到门口，三个人就已经走在一起了。"
		"reject": return "工作人员继续劝说，登记员忽然停笔，第三人转头看侧窗。关好观察缝，等他们走远。"
		"open": return "门锁一响，三个人同时抬头，分头闯了进来。"
		"escape": return "三个人的脚步声渐渐远了。去合上侧边的观察缝。"
		"slit": return "观察缝已封住，三人沿来路离开。社区回拨确认有限采购路线开放。"
	return ""
