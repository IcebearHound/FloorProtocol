extends RefCounted
## The host owns destruction; only the robot viewport owns its camera motion.
const Space=preload("res://scripts/campaign/campaign_space.gd")
var FLANKS:
	get: return [Space.point(c,"A02",Vector3(-51,.15,-5)),Space.point(c,"A02",Vector3(-47,.15,2))]
const CUT_TIME=3.8
const Plan=preload("res://scripts/campaign/house_priority.gd")
const Watch=preload("res://scripts/campaign/under_watch.gd")
var inspector
const PREFS="user://five-day-camera.cfg"
var _world: WeakRef
var w:
	get: return _world.get_ref() if _world else null
	set(value): _world=weakref(value)
var c
var reduced=false
var feed: TextureRect
var loss_label
var impact_bearing=0.
var effect: ShaderMaterial
var heard=-1.0
var wreck_id=0
var impact: AudioStreamPlayer3D
var channel_impact: AudioStreamPlayer
var witness=false
var transmission: CanvasLayer
var shared_picture: TextureRect

# The last few seconds are a story shot, not a phone app: cooperation,
# phone power and which page a teammate had open do not own playback.
func share(age: float):
	c.spiderbot.ensure_optics()
	if not is_instance_valid(transmission):
		transmission=CanvasLayer.new()
		transmission.name="LastTransmission"; transmission.layer=110
		w.root.add_child(transmission)
		var matte=ColorRect.new(); matte.color=Color.BLACK
		transmission.add_child(matte); matte.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		var picture=TextureRect.new(); picture.name="Sensor"
		picture.expand_mode=TextureRect.EXPAND_IGNORE_SIZE
		picture.stretch_mode=TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		matte.add_child(picture); picture.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		picture.material=ShaderMaterial.new()
		picture.material.shader=preload("res://shaders/spider_break.gdshader")
		shared_picture=picture
	shared_picture.texture=c.spiderbot.viewport.get_texture()
	shared_picture.material.set_shader_parameter("quiet",reduced)
	shared_picture.material.set_shader_parameter("clock",age)

func unshare():
	if is_instance_valid(transmission):
		transmission.hide()
		transmission.queue_free()
	transmission=null
	shared_picture=null

func setup(world):
	w=world; c=w.c
	var config=ConfigFile.new()
	if config.load(PREFS)==OK: reduced=bool(config.get_value("camera","reduced_robot_roll",false))
	impact=AudioStreamPlayer3D.new(); w.root.add_child(impact); impact.stream=load("res://assets/audio/robot_break.wav"); impact.bus="SFX"; impact.volume_db=-18; impact.max_distance=45; impact.unit_size=7
	channel_impact=AudioStreamPlayer.new(); w.root.add_child(channel_impact); channel_impact.stream=impact.stream; channel_impact.bus="SFX"; channel_impact.volume_db=-18
func restore():
	unshare()
	Watch.release(inspector); inspector=null
	feed=null; loss_label=null; effect=null; heard=-1; wreck_id=0; impact=null; channel_impact=null; witness=false
func owns(key: String) -> bool: return key.begins_with("lure_flank_")
func members() -> Array: return c.model.data.five_day.world.actors.keys().filter(func(key): return owns(str(key)))
func initialize():
	for i in FLANKS.size():
		var key="lure_flank_"+str(i)
		if c.model.data.five_day.world.actors.has(key): continue
		w.spawn_actor(key,3+i,FLANKS[i],"flank_wait")
		c.model.data.five_day.world.actors[key]["flank"]=i

func move(body: CharacterBody3D,state: Dictionary,delta: float):
	body.precise_steps=true; body.max_step=.38; body.travel_speed=1.5; body.moving=false
	var f=c.model.data.five_day; var s=f.world.get("lure",{}); var bot=c.spiderbot.actor
	if not is_instance_valid(bot) or f.event!="D4-04": return
	if w.lure.safety.move(body,state,delta): return
	if c.model.data.spiderbot.get("destroyed",false): state.phase="wreck_wait"
	elif int(s.get("away_index",0))>=Plan.flank_after(f) and s.get("source","")=="bot": state.phase="flank_approach"
	if state.phase=="flank_wait": return
	var angle=PI*.65 if int(state.flank)==0 else PI*1.6
	var goal=bot.global_position+Vector3(cos(angle),0,sin(angle))*1.05
	if body.global_position.distance_to(goal)>.3: body.travel(c,goal,delta)
	else:
		var toward=bot.global_position-body.global_position; body.rotation.y=atan2(toward.x,toward.z)
	for p in c.game.players.values():
		body.pursuit.present_target(c,body,p,1.45)

func resume_actor(body: CharacterBody3D,state: Dictionary):
	# "idle" selects the actual walk cycle while moving and stops it at the wreck.
	state.phase="wreck_wait" if c.model.data.spiderbot.get("destroyed",false) else "flank_wait"
	body.avatar.locomotion="idle" if state.phase=="wreck_wait" else "walk"

func ready() -> bool:
	var f=c.model.data.five_day; var bot=c.spiderbot.actor
	if f.event!="D4-04" or not f.done.has("distance") or not f.world.lure.get("minimum_lure_complete",false) or not is_instance_valid(bot): return false
	if not w.lure.guard("D4-04","distance",{"id":0}).is_empty(): return false
	if members().size()!=FLANKS.size(): return false
	for key in members()+w.intrusion.members():
		if not is_instance_valid(w.actors.get(key)) or w.actors[key].global_position.distance_to(bot.global_position)>2.4 or not c.game.clear_line(w.actors[key].global_position+Vector3.UP*.7,bot.global_position+Vector3.UP*.25): return false
	return true

func wreck_move(body: CharacterBody3D,state: Dictionary,delta: float):
	var bot=c.spiderbot.actor
	if not is_instance_valid(bot): return
	var angle=int(state.room)*TAU/3
	var goal=bot.global_position+Vector3(cos(angle),0,sin(angle))*1.2
	if body.global_position.distance_to(goal)>.35: body.travel(c,goal,delta)
	else:
		var toward=bot.global_position-body.global_position; body.rotation.y=atan2(toward.x,toward.z)

func tick():
	if c.model.data.five_day.event!="D4-04" or c.model.data.spiderbot.get("destroyed",false): return
	if ready(): destroy()

func destroy():
	if not c.game.authority or not ready() or c.model.data.spiderbot.get("destroyed",false): return
	var robot=c.model.data.spiderbot; var s=c.model.data.five_day.world.lure; var at=c.spiderbot.actor.position; var now=float(c.model.data.total_time)
	var actions=[]
	for id in c.spiderbot.sessions: actions.append({"operator":int(id),"action":str(c.spiderbot.sessions[id].action)})
	robot["last_record"]={"position":[at.x,at.y,at.z],"yaw":c.spiderbot.actor.rotation.y,"battery":float(robot.battery),"at":now,"actions":actions,"route":s.get("bot_trail",[]).duplicate(true),"device":"community-unit"}
	# Publish the same side of impact even if a peer is still interpolating
	# the pursuer, or joins after the attack started.
	var toward=w.actors.lure_flank_0.position-at
	robot.last_record["impact_yaw"]=atan2(-toward.x,-toward.z) if Vector2(toward.x,toward.z).length()>.38 else robot.yaw
	robot["destroyed"]=true; robot["destroyed_at"]=now; robot["signal_lost_at"]=now+CUT_TIME; robot.position=[at.x,at.y,at.z]; robot.yaw=c.spiderbot.actor.rotation.y; robot.speed=0
	c.spiderbot.actor.velocity=Vector3.ZERO; c.spiderbot.actor.cancel_jump(); c.spiderbot.release(0)
	c.model.data.five_day.world.preparation.bot_alarm=false; s.source="wreck"
	for key in w.intrusion.members(): c.model.data.five_day.world.actors[key].phase="lure_wreck"
	for key in members()+w.intrusion.members():
		if is_instance_valid(w.actors.get(key)): w.actors[key].play_action("attack",.8)
	c.model.record_activity("机器狗最后记录","机器狗在北侧通道被掀翻，画面中断。最后位置见设备记录。",0)
	w.commit()

func ended() -> bool:
	var s=c.model.data.spiderbot
	return s.get("destroyed",false) and float(c.model.data.total_time)>=float(s.get("signal_lost_at",INF))

func page(console):
	witness=false
	feed=console.feed; effect=null; loss_label=null
	var option=CheckBox.new(); option.name="ReducedRobotRoll"
	option.text="减弱翻滚"; option.accessibility_name="减弱机器狗翻滚镜头（静态倾斜）"
	option.button_pressed=reduced; option.mouse_default_cursor_shape=Control.CURSOR_POINTING_HAND
	console.strip.add_child(option)
	option.toggled.connect(func(value):
		reduced=value; var config=ConfigFile.new(); config.load(PREFS); config.set_value("camera","reduced_robot_roll",value); config.save(PREFS))
	if console.dead:
		effect=ShaderMaterial.new()
		effect.shader=preload("res://shaders/spider_break.gdshader")
		feed.material=effect
		loss_label=preload("res://scripts/campaign/wreck_recorder.gd").new()
		loss_label.setup(console,c.public.spiderbot.last_record,option,c)
		console.badge.text="北巷尽头    /    最后电量 %d%%"%int(c.public.spiderbot.get("last_record",{}).get("battery",0))

func fall(camera: Camera3D,bot: Node3D,yaw: float,age: float):
	# One shoulder strikes the ground. The sensor lands looking up the
	# flank from which the physical pursuer arrived. Don't spin the horizon
	# for the entire transmission, or touch the human's camera.
	var turn=smoothstep(.07,.53,age)
	var drop=smoothstep(.21,.49,age)
	var wobble=sin(clampf((age-.49)*PI/.236,0.,PI))
	var bounce=wobble*.051
	var tilt=turn*1.263-wobble*.127+.047*smoothstep(.67,.85,age)
	var pitch=.491*turn+sin(minf(age,.49)*PI/.49)*.342+wobble*.072
	var height=.28-.129*drop+.153*sin(clampf(age/.49,0.,1.)*PI)+bounce
	# Static tilt has much less vertical coverage than the sideways lens.
	# Give the approaching eyes clearance without a second camera move.
	if reduced: turn=1.; tilt=.28; pitch=.874; height=.212
	var bearing=lerp_angle(yaw,impact_bearing,turn)
	var forward=Vector3.FORWARD.rotated(Vector3.UP,bearing)
	camera.global_position=bot.global_position+Vector3.UP*height+forward*lerpf(.245,.306,turn)
	camera.global_rotation=Vector3(pitch,bearing,tilt)

func wreck_tick(_delta: float,s: Dictionary):
	var bot=c.spiderbot.actor; var now=float(c.public.total_time); var age=maxf(0,now-float(s.get("destroyed_at",0))); var lost=now>=float(s.get("signal_lost_at",0))
	bot.position=Vector3(s.position[0],s.position[1],s.position[2]); bot.rotation.y=float(s.yaw); bot.velocity=Vector3.ZERO; bot.visible=not s.packed; bot.area.collision_layer=0; bot.light.visible=false
	if wreck_id!=bot.get_instance_id():
		wreck_id=bot.get_instance_id()
		bot.gait.settle(); bot.gait.lit(false); bot.gait.sounding(false,0.); bot.shade.hide()
		bot.visual.transform=Transform3D(Basis(Vector3.BACK,PI*.5),Vector3(.123,0,0))
		impact_bearing=float(s.yaw)
		var attacker=w.actors.get("lure_flank_0")
		if is_instance_valid(attacker):
			var vector=attacker.global_position-bot.global_position
			if Vector2(vector.x,vector.z).length()>.38: impact_bearing=atan2(-vector.x,-vector.z)
		impact_bearing=float(s.get("last_record",{}).get("impact_yaw",impact_bearing))
		var bounds=preload("res://scripts/asset_library.gd").new().bounds(bot.visual); bot.visual.position.y+=.015-bounds.position.y
		for key in ["spiderbot_wreck_shell","spiderbot_motor_audio"]:
			var damage=w.Assets.instantiate(key)
			if key=="spiderbot_wreck_shell": bot.Walker.wreck(damage)
			bot.add_child(damage)
	# The figure is in the alley, not in the phone. Observers and returning
	# peers see the same moment even when they never opened this feed.
	if is_instance_valid(inspector) or not lost:
		inspector=Watch.follow(inspector,w.actors.get("lure_flank_0"),c.public.five_day,bot,impact_bearing,CUT_TIME if lost else age,CUT_TIME)
	var broadcasting=not lost and c.public.five_day.event=="D4-04"
	if broadcasting: share(age)
	else: unshare()
	var viewing=c.spiderbot.viewing()
	var console=c.spiderbot.console
	if viewing and is_instance_valid(console) and console.is_visible_in_tree() and not console.dead:
		c.handbook.open("spiderbot",false)
		console=c.spiderbot.console
		witness=not lost and c.public.five_day.event=="D4-04"
	if not viewing or not is_instance_valid(console) or not console.is_visible_in_tree():
		witness=false; viewing=false
	if is_instance_valid(c.spiderbot.viewport):
		c.spiderbot.viewport.render_target_update_mode=SubViewport.UPDATE_ALWAYS if broadcasting else SubViewport.UPDATE_DISABLED
		if broadcasting:
			fall(c.spiderbot.camera,bot,float(s.yaw),age)
	if viewing and console.dead:
		console.status.text="翻覆    /    图传故障"
		if witness and age>=CUT_TIME+1.35:
			witness=false
			if age<CUT_TIME+2.35:
				var signal_view=preload("res://scripts/campaign/stray_signal.gd").new()
				if signal_view.tune(console,c.handbook.phone,reduced,now): console.echo=signal_view
				else: signal_view.free()
		if is_instance_valid(console.echo): console.echo.tick(now,reduced)
		var secure=c.public.five_day.event=="D4-04" and not c.public.five_day.done.has("close")
		if is_instance_valid(loss_label): loss_label.present(lost,is_instance_valid(console.echo),witness,secure)
		if is_instance_valid(effect):
			effect.set_shader_parameter("quiet",reduced)
			effect.set_shader_parameter("clock",minf(age,CUT_TIME))
			effect.set_shader_parameter("lost",lost)
	if heard!=float(s.get("destroyed_at",0)):
		heard=float(s.get("destroyed_at",0))
		if age<CUT_TIME:
			if broadcasting or viewing: channel_impact.play()
			else: impact.global_position=bot.global_position; impact.play()
