extends RefCounted
## The host owns destruction; only the robot viewport owns its camera motion.
const Space=preload("res://scripts/campaign/campaign_space.gd")
var FLANKS:
	get: return [Space.point(c,"A02",Vector3(-51,.15,-5)),Space.point(c,"A02",Vector3(-47,.15,2))]
const CUT_TIME=3.8
const PREFS="user://five-day-camera.cfg"
var _world: WeakRef
var w:
	get: return _world.get_ref() if _world else null
	set(value): _world=weakref(value)
var c
var reduced=false
var feed: TextureRect
var loss_label: Label
var effect: ShaderMaterial
var heard=-1.0
var wreck_id=0
var impact: AudioStreamPlayer3D
var channel_impact: AudioStreamPlayer
var page_destroyed=false

func setup(world):
	w=world; c=w.c
	var config=ConfigFile.new()
	if config.load(PREFS)==OK: reduced=bool(config.get_value("camera","reduced_robot_roll",false))
	impact=AudioStreamPlayer3D.new(); w.root.add_child(impact); impact.stream=load("res://assets/audio/robot_break.wav"); impact.bus="SFX"; impact.volume_db=-18; impact.max_distance=45; impact.unit_size=7
	channel_impact=AudioStreamPlayer.new(); w.root.add_child(channel_impact); channel_impact.stream=impact.stream; channel_impact.bus="SFX"; channel_impact.volume_db=-18
func restore(): feed=null; loss_label=null; effect=null; heard=-1; wreck_id=0; impact=null; channel_impact=null; page_destroyed=false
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
	elif int(s.get("away_index",0))>=4 and s.get("source","")=="bot": state.phase="flank_approach"
	if state.phase=="flank_wait": return
	var angle=PI*.65 if int(state.flank)==0 else PI*1.6
	var goal=bot.global_position+Vector3(cos(angle),0,sin(angle))*1.05
	if body.global_position.distance_to(goal)>.3: body.travel(c,goal,delta)
	else:
		var toward=bot.global_position-body.global_position; body.rotation.y=atan2(toward.x,toward.z)
	for p in c.game.players.values():
		body.pursuit.present_target(c,body,p,1.45)

func resume_actor(body: CharacterBody3D,state: Dictionary):
	body.avatar.locomotion="walk"
	state.phase="wreck_wait" if c.model.data.spiderbot.get("destroyed",false) else "flank_wait"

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
	robot["destroyed"]=true; robot["destroyed_at"]=now; robot["signal_lost_at"]=now+CUT_TIME; robot.position=[at.x,at.y,at.z]; robot.yaw=c.spiderbot.actor.rotation.y; robot.speed=0
	c.spiderbot.actor.velocity=Vector3.ZERO; c.spiderbot.actor.cancel_jump(); c.spiderbot.release(0)
	c.model.data.five_day.world.preparation.bot_alarm=false; s.source="wreck"
	for key in w.intrusion.members(): c.model.data.five_day.world.actors[key].phase="lure_wreck"
	for key in members()+w.intrusion.members():
		if is_instance_valid(w.actors.get(key)): w.actors[key].play_action("attack",.8)
	c.model.record_activity("机器狗最后记录","机器狗在北侧通道被掀翻，画面中断。最后位置见设备记录。",0)
	c.send_message(0,"机器狗无信号。先关闭入口，今夜不用取回残骸。"); w.commit()

func ended() -> bool:
	var s=c.model.data.spiderbot
	return s.get("destroyed",false) and float(c.model.data.total_time)>=float(s.get("signal_lost_at",INF))

func page(image: TextureRect):
	feed=image; effect=ShaderMaterial.new()
	var shader=Shader.new()
	shader.code="shader_type canvas_item; uniform float fault=0.0; uniform float clock=0.0; uniform bool lost=false; void fragment(){ if(lost){ COLOR=vec4(0.015,0.022,0.025,1.0); } else { vec2 p=UV; float row=floor(UV.y*42.0); p.x+=sin(row*7.0+floor(clock*8.0))*0.06*fault; vec4 color=texture(TEXTURE,clamp(p,vec2(0.0),vec2(1.0))); COLOR=vec4(color.rgb*(1.0-0.25*fault),color.a); }}"
	effect.shader=shader; feed.material=effect
	loss_label=c.label("无信号",28); preload("res://scripts/horror_typography.gd").apply(loss_label); feed.add_child(loss_label); loss_label.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT); loss_label.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER; loss_label.vertical_alignment=VERTICAL_ALIGNMENT_CENTER; loss_label.mouse_filter=Control.MOUSE_FILTER_IGNORE; loss_label.visible=false
	var option=CheckBox.new(); option.text="减弱机器狗翻滚镜头（静态倾斜）"; option.button_pressed=reduced; c.panel_body.add_child(option)
	option.toggled.connect(func(value):
		reduced=value; var config=ConfigFile.new(); config.load(PREFS); config.set_value("camera","reduced_robot_roll",value); config.save(PREFS))
	var s=c.public.spiderbot
	page_destroyed=s.get("destroyed",false)
	if s.get("destroyed",false):
		var record=s.get("last_record",{})
		c.paragraph("最后位置：北侧诱导通道终点\n无信号 · 最后电量：%d%%\n今夜无需取回残骸。"%int(record.get("battery",0)))

func wreck_tick(_delta: float,s: Dictionary):
	var bot=c.spiderbot.actor; var now=float(c.public.total_time); var age=maxf(0,now-float(s.get("destroyed_at",0))); var lost=now>=float(s.get("signal_lost_at",0))
	bot.position=Vector3(s.position[0],s.position[1],s.position[2]); bot.rotation.y=float(s.yaw); bot.velocity=Vector3.ZERO; bot.visible=not s.packed; bot.area.collision_layer=0; bot.light.visible=false
	if wreck_id!=bot.get_instance_id():
		wreck_id=bot.get_instance_id(); bot.visual.rotation.z=PI/2
		var bounds=preload("res://scripts/asset_library.gd").new().bounds(bot.visual); bot.visual.position.y+=.015-bounds.position.y
		for key in ["spiderbot_wreck_shell","spiderbot_motor_audio"]:
			bot.add_child(w.Assets.instantiate(key))
	var viewing=c.spiderbot.viewing()
	if viewing and not page_destroyed: c.handbook.open("spiderbot",false)
	if is_instance_valid(c.spiderbot.viewport):
		c.spiderbot.viewport.render_target_update_mode=SubViewport.UPDATE_ALWAYS if viewing and not lost else SubViewport.UPDATE_DISABLED
		if viewing and not lost:
			var camera=c.spiderbot.camera
			camera.global_position=bot.global_position+Vector3(0,.65+sin(minf(age,3)*PI)*.08,0)
			camera.global_rotation=Vector3(.12 if reduced else sin(age*5.0)*1.0,float(s.yaw),.28 if reduced else age*TAU*.85)
		if is_instance_valid(c.spiderbot.status): c.spiderbot.status.text="无信号 · 设备损毁 · 最后位置已保存" if lost else "机体翻覆 · 传输故障"
		if is_instance_valid(c.spiderbot.team_status): c.spiderbot.team_status.text="诱导任务记录保留\n无需当夜回收"
	if is_instance_valid(effect): effect.set_shader_parameter("clock",age); effect.set_shader_parameter("fault",clampf((age-1.2)/2.0,0,1)); effect.set_shader_parameter("lost",lost)
	if is_instance_valid(loss_label): loss_label.visible=lost
	if heard!=float(s.get("destroyed_at",0)):
		heard=float(s.get("destroyed_at",0))
		if age<CUT_TIME:
			if viewing: channel_impact.play()
			else: impact.global_position=bot.global_position; impact.play()
