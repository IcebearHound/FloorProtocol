extends Node3D
## Private sights in the two already-playable walks home. No new checkpoint,
## collision, interaction area or network actor. All distances are HouseA's.
const Craft=preload("res://scripts/campaign/feast_fittings.gd")
const Pottery=preload("res://scripts/campaign/opposite_setting.gd")
const PRINT=preload("res://assets/fonts/汇文明朝体.otf")
const DINNER=Vector3(4.07,2.01,.04)
const SET=AABB(Vector3(3.39,.52,-2.22),Vector3(2.18,3.24,4.47))
enum { ORDINARY, BANQUET, PASSAGE }
var night=ORDINARY
var dishes: Node3D
var layer=1
var wedding: Node3D
var funeral: Node3D
var lamps=[]
var dye
var noticed=0.
var turned=0.
var called=false
var changed=false
var answer=0.
var passage
var pending: Array[Callable]=[]

static func occasion(view: Dictionary) -> int:
	if view.get("stage")!="home": return ORDINARY
	var f=view.get("five_day",{})
	if f.get("failed",false): return ORDINARY
	var done=f.get("done",{})
	match f.get("event",""):
		"D1-05":
			if done.has("paper_map") or done.has("store"): return BANQUET
		"D2-04":
			if done.has("escape"): return PASSAGE
	return ORDINARY

static func sync(c,dt: float):
	var room=c.home_lighting.memory
	if not is_instance_valid(room): return
	var local=room.get_node_or_null("ReturnFeast")
	var night_now=occasion(c.public)
	if local and local.night!=night_now:
		local.retire()
		local=null
	if night_now==ORDINARY or c.paused or c.failure or not is_instance_valid(c.game.local_player): return
	var p=c.game.local_player
	if not local:
		# Fit while the player is still outside. Neither the main menu nor a
		# dedicated server has to build a room that nobody there can see.
		if DisplayServer.get_name()=="headless" or room.global_position.distance_squared_to(p.global_position)>22.*22.: return
		local=new()
		local.name="ReturnFeast"
		local.night=night_now
		local.layer=room.layer
		local.hide()
		room.add_child(local)
		if night_now==BANQUET:
			local.banquet(c)
		else:
			local.passage=preload("res://scripts/campaign/return_gallery.gd").new()
			local.passage.install(local)
	# Spread construction over the walk back. A save restored inside the
	# house needs the complete picture before the first visible frame.
	while not local.pending.is_empty():
		local.pending.pop_front().call()
		if local.pending.is_empty():
			local.reveal(c)
		elif room.global_position.distance_squared_to(p.global_position)>8.*8.: return
	if c.game.phase!="playing" or c.game.ui_block or not p.camera.current or p.hidden or p.downed or p.captured: return
	if night_now==BANQUET:
		local.watch(c,p.camera,minf(dt,.08))
	else:
		local.passage.watch(c,p.camera,minf(dt,.08))

func retire():
	hide()
	get_parent().remove_child(self)
	queue_free()

func _exit_tree():
	if is_instance_valid(dishes): dishes.show()

func reveal(c):
	if night==BANQUET:
		var service=c.map.get_node_or_null("Buildings/HouseA/PlaceSettings")
		if service and service.visible:
			dishes=service
			dishes.hide()
	show()

func pivot(label: String,parent: Node3D) -> Node3D:
	var n=Node3D.new()
	n.name=label
	parent.add_child(n)
	return n

func inscription(parent: Node3D,at: Vector3,words: String,height: float,tint: Color) -> Label3D:
	var n=Label3D.new()
	n.text="\n".join(words.split(""))
	n.font=PRINT
	n.font_size=128
	n.line_spacing=0
	n.pixel_size=height/128.
	n.modulate=tint
	n.outline_size=0
	n.shaded=true
	n.double_sided=false
	n.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	n.layers=layer
	n.position=at
	n.visibility_range_end=14.
	parent.add_child(n)
	return n

func glow(parent: Node3D,at: Vector3,tint: Color,strength: float,reach: float) -> OmniLight3D:
	var bulb=OmniLight3D.new()
	bulb.position=at
	bulb.light_energy=strength
	bulb.light_color=tint
	bulb.omni_range=reach
	bulb.light_specular=.41
	bulb.light_cull_mask=layer
	bulb.light_bake_mode=Light3D.BAKE_DISABLED
	bulb.distance_fade_enabled=true
	bulb.distance_fade_begin=9.
	bulb.distance_fade_length=3.
	parent.add_child(bulb)
	return bulb

func banquet(c):
	var bay=pivot("EastWindow",self)
	bay.position=Vector3(5.445,0,.02)
	bay.rotation.y=-PI*.5
	dye=Craft.new()
	pending.append(dye.portiere.bind(-1.))
	pending.append(dye.portiere.bind(1.))
	pending.append(dye.medallion)
	pending.append(dye.table)
	pending.append(dye.mount.bind(bay,"Canopy",layer))
	pending.append(setting.bind(bay))
	var bank=c.game.sound.samples
	if not bank.has("feast_porcelain"): pending.append(clink.bind(bank,"feast_porcelain",1107.))
	if not bank.has("feast_reply"): pending.append(clink.bind(bank,"feast_reply",673.))

func clink(bank: Dictionary,key: String,hz: float):
	bank[key]=Pottery.clink(hz)

func setting(bay: Node3D):
	wedding=pivot("Red",bay)
	funeral=pivot("White",bay)
	var red=Craft.new()
	red.double_joy()
	red.chopsticks(false)
	red.mount(wedding,"PaperCut",layer)
	var white=Craft.new()
	white.chopsticks(true)
	white.mount(funeral,"Incense",layer)
	var smoke=Pottery.HotPlate.plume()
	smoke.name="ThreeSticks"
	smoke.layers=layer
	smoke.position=Vector3(0.,1.994,1.78)
	smoke.scale=Vector3(.704,1.72,1.)
	smoke.set_meta("optical_only",true)
	funeral.add_child(smoke)
	inscription(funeral,Vector3(0.,2.31,.163),"奠",.91,Craft.NIGHT)
	for side in [-1,1]:
		var at=Vector3(.91*side,2.201,.139)
		inscription(wedding,at,"百年好合" if side==1 else "永结同心",.219,Craft.GOLD)
		inscription(funeral,at,"今夜回魂" if side==1 else "生人回避",.219,Craft.NIGHT)
		lamps.append(glow(bay,Vector3(side*1.108,2.447,.928),Color.WHITE,1.,3.18))
	var plaque=Vector3(0.,1.797,1.455)
	inscription(wedding,plaque,"第七席",.103,Craft.GOLD)
	inscription(funeral,plaque,"当值人之位",.082,Craft.GOLD)
	glow(bay,Vector3(0,1.98,1.89),Color("ffbd7b"),.39,1.42)
	change(false)

func change(white: bool):
	changed=white
	wedding.visible=not white
	funeral.visible=white
	dye.mourning(white)
	for lamp in lamps:
		lamp.light_color=Color("b7deeb") if white else Color("ff5a32")
		lamp.light_energy=.79 if white else 1.12

func watch(c,eye: Camera3D,dt: float):
	var at=to_local(eye.global_position)
	if at.y>3.78 or at.y<.5 or at.x< -2.6 or at.x>5.62 or absf(at.z)>6.: return
	if answer>0.:
		answer-=dt
		if answer<=0.: c.game.sound.spatial("feast_reply",to_global(DINNER+Vector3(.03,-.5,-.32)),-13.)
	if changed or not c.public.five_day.done.has("store"): return
	if not called:
		called=true
		c.game.sound.spatial("feast_porcelain",to_global(DINNER+Vector3(0,-.54,.31)),-12.)
	if noticed<.23:
		var look=to_global(DINNER)
		if eye.is_position_in_frustum(look) and c.game.clear_line(eye.global_position,look):
			noticed+=dt
		else: noticed=0.
		return
	# Switch only after the entire arrangement, including both outside
	# tassels, has passed behind the eye. Zooming cannot trigger a cut.
	var forward=global_basis.inverse()*(-eye.global_basis.z)
	if (SET.get_support(forward)-at).dot(forward)<-.045:
		turned+=dt
	else: turned=0.
	if turned<.21: return
	change(true)
	c.game.sound.spatial("cloth",to_global(Vector3(4.78,2.43,.3)),-14.)
	answer=.36
