extends RefCounted
const Space=preload("res://scripts/campaign/campaign_space.gd")
## Day-four visitors and a small, host-recorded optical clip. Saved JPEG frames
## are actual rendered images, never a reconstruction of inferred identities.
var CAMERA_AT:
	get: return Space.point(c,"A02",Vector3(-11.7,2.8,-18.8))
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
var replay_clock=0.0
var replay_age=0.0
var replay_submitted=false
var replay_retry_clock=0.0
var replay_station="computer"
var replay_sessions={}
var replay_feed: TextureRect
var replay_caption: Label
var textures=[]
var privacy_screen: Node3D
var privacy_leaf: Node3D
var privacy_upper: MeshInstance3D
var privacy_leaf_y=0.0
var privacy_roll_top=0.0

func setup(world):
	w=world; c=w.c; generation+=1
	var target=c.targets.get("camera_entry")
	if is_instance_valid(target):
		original_camera={"transform":target.transform,"approach":target.get_meta("approach",target.position),"normal":target.get_meta("surface_normal",Vector3.DOWN)}
		target.global_position=c.ORIGIN+CAMERA_AT
		target.set_meta("approach",target.get_parent().to_local(c.ORIGIN+Space.point(c,"A02",Vector3(-11.7,.1,-17.7))))
		target.set_meta("surface_normal",Vector3.BACK)

func restore():
	generation+=1; capture_pending=false; textures=[]; replay_feed=null; replay_caption=null; replay_sessions.clear()
	if c and not original_camera.is_empty() and is_instance_valid(c.targets.get("camera_entry")):
		var target=c.targets.camera_entry; target.transform=original_camera.transform; target.set_meta("approach",original_camera.approach); target.set_meta("surface_normal",original_camera.normal)
	original_camera={}; privacy_screen=null; privacy_leaf=null; privacy_upper=null

func initialize(event: String):
	if event!="D4-01": return
	var f=c.model.data.five_day
	f.world["group_visit"]={"age":0.0,"frames":[],"next_frame":0.0,"slit":false,"slit_progress":0.0,"departure":false}
	for i in 3:
		w.spawn_actor("group_"+str(i),[2,0,1][i],Space.point(c,"A02",Vector3(-22+i*.7,.2,-13+i*.3)),"arriving")
		f.world.actors["group_"+str(i)]["leg"]=0

func owns_actor(key: String) -> bool: return key.begins_with("group_")
func members() -> Array:
	return c.model.data.five_day.world.actors.keys().filter(func(key): return owns_actor(str(key)))
func all_phase(phase: String) -> bool:
	return members().size()==3 and members().all(func(key): return c.model.data.five_day.world.actors[key].phase==phase)

func guard(event: String,task: String,_who: Dictionary) -> String:
	if event!="D4-01": return ""
	var s=c.model.data.five_day.world.group_visit
	if task in ["ask","open","reject"] and not all_phase("waiting"): return "三名来人正在从同一条小路走到门前。"
	if task=="camera" and s.frames.size()<3: return "门前摄像头正在保存来路影像，请稍后在电脑回看。"
	if task=="escape" and not w.isolated(): return "把三名入侵者都引到屋外，全队回屋后亲手关闭入口。"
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
			w.set_door("home_door",true)
			for key in members():
				var actor=f.world.actors[key]; actor.chasing=true; actor.target=int(who.id); actor.until=float(c.model.data.total_time)+.8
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

func move(key: String,body: CharacterBody3D,state: Dictionary,delta: float):
	var index=int(key.trim_prefix("group_")); var visitor=c.Layout.home_point(c,"Visitor")
	# The original arrival lanes take each actor through the porch step and
	# posts. Only fan out on the supported slab beyond those original landings.
	var landing=visitor+Vector3([.1,0,-.1][index],0,[1.8,0,.9][index])
	var waiting=visitor+Vector3([.44,0.0,-.56][index],0,[.19,-.06,.34][index])
	body.travel_speed=1.5; body.max_step=.38; body.moving=false
	match str(state.phase):
		"arriving":
			var leg=int(state.leg)
			var goal=c.ORIGIN+Space.point(c,"A02",Vector3(-13+(index-1)*.65,.2,-13.8)) if leg==0 else landing if leg==1 else waiting
			body.travel(c,goal,delta) if leg==0 else body.move_direct(goal,delta)
			if (body.global_position.distance_to(goal)<.35 if leg<2 else body.near(goal,.10)):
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
			body.rotation.y=PI/2
			if c.model.data.five_day.world.group_visit.slit: state.phase="leaving"
		"leaving":
			var goal=c.ORIGIN+Space.point(c,"A02",Vector3(-22+(index-1)*.65,.2,-13+index*.4))
			body.travel(c,goal,delta)
			if body.global_position.distance_to(goal)<.55: state.phase="left"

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
	f.world.group_visit.frames.append({"at":float(c.model.data.total_time),"jpeg":Marshalls.raw_to_base64(frame.save_jpg_to_buffer(.72))})
	w.commit()

func open_replay():
	c.open_panel("five_group_replay")

func panel(key: String) -> bool:
	if key!="five_group_replay": return false
	# Leave the original transcript lane (y=575 in the 1440x900 UI) clear.
	# The shared panel's normal layout is restored by the existing close/open.
	c.panel.position=Vector2(245,32); c.panel.size=Vector2(950,520)
	var style=c.panel.get_theme_stylebox("panel").duplicate() as StyleBox
	style.content_margin_top=0; style.content_margin_bottom=0
	c.panel.add_theme_stylebox_override("panel",style)
	var header=HBoxContainer.new(); header.add_theme_constant_override("separation",16); c.panel_body.add_child(header)
	var title=c.label("门前监控 · 来路录像（无音轨）",19)
	title.autowrap_mode=TextServer.AUTOWRAP_OFF; title.vertical_alignment=VERTICAL_ALIGNMENT_CENTER; header.add_child(title)
	var close=c.handbook.phone.button("关闭 · Esc",c.close_panel,160)
	close.name="GroupReplayClose"; close.autowrap_mode=TextServer.AUTOWRAP_OFF; header.add_child(close)
	var frames=c.public.five_day.world.get("group_visit",{}).get("frames",[])
	textures=[]; replay_index=0; replay_clock=0; replay_age=0; replay_submitted=false; replay_retry_clock=0
	for frame in frames:
		var image=Image.new()
		if image.load_jpg_from_buffer(Marshalls.base64_to_raw(frame.jpeg))==OK: textures.append(ImageTexture.create_from_image(image))
	replay_feed=TextureRect.new(); replay_feed.custom_minimum_size=Vector2(680,366); replay_feed.expand_mode=TextureRect.EXPAND_IGNORE_SIZE; replay_feed.stretch_mode=TextureRect.STRETCH_KEEP_ASPECT_CENTERED; c.panel_body.add_child(replay_feed)
	replay_caption=c.label("",18); c.panel_body.add_child(replay_caption)
	update_replay_caption()
	if not textures.is_empty(): replay_feed.texture=textures[0]
	if c.public.five_day.event=="D4-01" and not c.public.five_day.done.has("camera"):
		replay_station="computer" if c.Reach.accessible(c.game.local_player,c.targets.computer) else "phone"
		c.request("five_group_view","start",replay_station)
	return true

func visuals(delta: float):
	update_privacy_screen()
	for i in 3:
		var actor=w.actors.get("group_"+str(i))
		if not is_instance_valid(actor) or actor.has_meta("group_props"): continue
		actor.set_meta("group_props",true)
		if i in [0,1]:
			var paper=w.visitors.asset("office/paper_single_sheet",.28); actor.add_child(paper); paper.position=Vector3(.2,1.1,.32); paper.rotation.x=PI/2
		if i==0: actor.add_child(w.Assets.instantiate("community_vest"))
		if i==1: actor.add_child(w.Assets.instantiate("visitor_clipboard"))
	if c.modal_key=="five_group_replay" and c.panel.visible and is_instance_valid(replay_feed) and replay_feed.is_visible_in_tree() and not textures.is_empty():
		replay_clock+=delta
		replay_age+=delta
		if replay_clock>=1.3: replay_clock=0; replay_index=(replay_index+1)%textures.size(); replay_feed.texture=textures[replay_index]
		update_replay_caption()
		if c.public.five_day.event=="D4-01":
			if c.public.five_day.done.has("camera"): replay_submitted=true
			elif not replay_submitted and replay_age>=maxf(6,1.3*textures.size()):
				replay_retry_clock=maxf(0,replay_retry_clock-delta)
				if replay_retry_clock<=0:
					# The host clock advances after visuals; confirmation can arrive later.
					replay_retry_clock=.5
					c.request("five_group_confirm","D4-01/camera",replay_station)

func update_replay_caption():
	if textures.is_empty(): replay_caption.text="暂无可播放画面"; return
	var f=c.public.five_day
	var state="首遍播放中 · 完整播放后自动记入核验"
	if f.get("done",{}).has("camera"): state="已记入核验 · 循环回看"
	elif f.get("event","")!="D4-01": state="存档录像 · 循环回看"
	replay_caption.text="历史画面 %s / %s   ·   %s"%[replay_index+1,textures.size(),state]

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
		"camera": return "门前录像已留存。三名来人一起从同一条小路走到了门前。"
		"reject": return "工作人员继续劝说，登记员忽然停笔，第三人转头看侧窗。关好观察缝，等他们走远。"
		"open": return "门锁一开，三人同时逼近。利用屋内回环把他们引出去，重新关门。"
		"escape": return "三名来人均已在屋外，入口重新关闭。侧边观察缝也要合好。"
		"slit": return "观察缝已封住，三人沿来路离开。社区回拨确认有限采购路线开放。"
	return ""
