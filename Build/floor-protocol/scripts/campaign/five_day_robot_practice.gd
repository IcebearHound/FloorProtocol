extends RefCounted
const Space=preload("res://scripts/campaign/campaign_space.gd")
## Reuses the native authoritative SpiderBot body and control heartbeat.
var DOCK:
	get: return Space.point(c,"A02",Vector3(-15.7,.15,-23))
var FETCH:
	get: return Space.point(c,"A02",Vector3(-16.1,.17,-27.8))
var ROUTE:
	get: return [Space.point(c,"A02",Vector3(-16.5,.15,-21)),Space.point(c,"A02",Vector3(-16.5,.05,-17)),Space.point(c,"A02",Vector3(-20.8,.05,-17))]
const ALARM_RADIUS=16.0
const ALARM_DRAIN=.35
var _world: WeakRef
var w:
	get: return _world.get_ref() if _world else null
	set(value): _world=weakref(value)
var c
var moved=[]
var cradle_layers={}
var cradle_deployed=true
var item: Node3D
const MeshKit=preload("res://scripts/campaign/casting_surface.gd")
const Walker=preload("res://scripts/campaign/service_walker.gd")
var sound: AudioStreamPlayer3D
var monitor: AudioStreamPlayer

func can_unpack() -> bool:
	var device=c.public.get("spiderbot",{})
	if not device.get("owned",false) or not device.get("packed",true) or device.get("destroyed",false): return false
	var p=c.game.local_player
	return p.inventory.equipped!="spiderbot" and int(preload("res://scripts/campaign/physical_items.gd").owned(c.public,p.peer_id).get("spiderbot",0))>0

func link_ready() -> bool:
	var device=c.public.get("spiderbot",{})
	return device.get("paired",false) and not device.get("packed",true) and not device.get("destroyed",false) and device.battery>0 and c.spiderbot.local_link()

func flat() -> bool:
	var device=c.public.get("spiderbot",{})
	return device.get("paired",false) and not device.get("packed",true) and not device.get("destroyed",false) and device.battery<=0

func dock_hint() -> String:
	if can_unpack(): return "[ E ] 拿出机器狗"
	var device=c.public.get("spiderbot",{})
	if device.get("destroyed",false) or not device.get("owned",false): return ""
	if device.get("packed",true):
		if c.game.local_player.inventory.equipped!="spiderbot": return ""
		return "[ E ] 放上充电座" if c.phone_power.chargers_powered(c.public) else "[ E ] 部署机器狗"
	return "[ R ] 接入机器狗" if link_ready() or flat() else ""

func at_shutter(key: String) -> bool:
	if key!="garage_front" or c.public.five_day.event!="D4-02": return false
	if c.public.five_day.done.has("lure"): return c.public.flags.get("garage_front_open",false)
	var s=c.public.five_day.world.get("preparation",{})
	return c.public.five_day.done.has("power") and int(s.get("route_index",0))<2 and not c.public.spiderbot.packed

func can_lift(s: Dictionary,bot: Node3D) -> bool:
	return s.get("stock_received",false) and not s.get("lure_tested",false) and not s.get("fetch_returned",false) and not s.get("cargo",false) and bot.position.distance_to(FETCH)<=.65 and c.game.clear_line(bot.global_position+Vector3.UP*.28,c.ORIGIN+FETCH)

# Keep the service pack in front of the pickup forks, not under the
# chassis. Only remove inward motion: backing off and steering still work.
func approach_cell(motion: Vector3,bot: Node3D,delta: float) -> Vector3:
	var f=c.model.data.five_day
	if f.event!="D4-02" or not f.world.get("preparation",{}).get("stock_received",false): return motion
	var s=f.world.get("preparation",{})
	if s.get("cargo",false) or s.get("fetch_returned",false): return motion
	var offset: Vector3=FETCH-bot.position; offset.y=0
	if offset.length_squared()>.59*.59 or not can_lift(s,bot): return motion
	var axis=offset.normalized().rotated(Vector3.UP,-bot.rotation.y-motion.z*delta*1.8)
	var inward=Vector2(axis.x,axis.z); var planar=Vector2(motion.x,motion.y)
	planar-=inward*maxf(0,planar.dot(inward))
	return Vector3(planar.x,planar.y,motion.z)

static func valid_turn(s: Dictionary) -> bool:
	return preload("res://scripts/campaign/five_day_workflow.gd").valid_drill(s)

static func going_home(s: Dictionary) -> bool:
	return s.get("escape_practiced",false) or s.has("turn_back")

func can_return(s: Dictionary,bot: Node3D) -> bool:
	if s.get("bot_alarm",false): return false
	if s.get("cargo",false): return true
	if not s.get("lure_tested",false): return false
	return bot.position.distance_to(DOCK)>.7 or int(s.get("return_index",0))<return_route(s).size()

func return_route(s: Dictionary={}) -> Array:
	var lane=w.lure.AWAY
	var route=lane.slice(0,int(s.get("turn_back",lane.size())))
	route.reverse()
	route.append_array([ROUTE[2],ROUTE[1],ROUTE[0],DOCK])
	return route

func completed(s: Dictionary) -> bool:
	# Existing five-marker runs predate the optional turn-back point.
	return s.get("escape_practiced",false) or (s.has("turn_back") and valid_turn(s) and int(s.get("return_index",0))>=return_route(s).size())

func recorded(s: Dictionary) -> int:
	if not s.get("lure_tested",false): return 0
	return clampi(int(s.get("escape_index",0)),0,w.lure.AWAY.size())

# Only the original pursuers following the siren can drop out of earshot.
# Flankers are approaching on their own and must not stop the recorded ride.
static func tail_gap(f: Dictionary,at: Vector3) -> float:
	var gap=0.
	var actors=f.world.get("actors",{})
	for key in actors:
		var actor=actors[key]
		if actor.get("phase","")!="lure_follow" or not str(key).begins_with("intruder_"): continue
		var pos=actor.position
		gap=maxf(gap,at.distance_squared_to(Vector3(pos[0],pos[1],pos[2])))
	return sqrt(gap)

func lost_tail(f: Dictionary) -> bool:
	return f.done.has("outside") and is_instance_valid(c.spiderbot.actor) and tail_gap(f,c.spiderbot.actor.position)>=ALARM_RADIUS

# A manual retreat may cross several earlier turns. Keep earned progress
# intact but resume from the actual leg instead of drawing through the block.
static func rejoin_leg(at: Vector3,points: Array,earned: int) -> int:
	if earned<=0: return 0
	var leg=passed_bends(at,points,0)
	return mini(earned,leg-1) if leg>0 else earned

# The furthest bend is a recording, not a live position. A driver may
# reverse partway before asking for a return or take over midway through
# one. Pick the inbound bend here without awarding a checkpoint.
static func home_leg(at: Vector3,points: Array,earned: int) -> int:
	var current=passed_bends(at,points,0)
	return current if current>0 else mini(earned,points.size()-1)

func can_follow(f: Dictionary,gap: float=-1.) -> bool:
	if f.event!="D4-04" or not f.done.has("outside") or f.done.has("distance"): return false
	var prep=f.world.preparation
	var pursuit=f.world.lure
	if pursuit.get("source","")!="bot" or not prep.get("bot_alarm",false) or int(pursuit.get("away_index",0))>=recorded(prep): return false
	return gap<ALARM_RADIUS if gap>=0. else not lost_tail(f)

# Assistance exists only in a live operator session. It never sets a
# checkpoint: tick() observes the same physical crossings as a manual drive.
static func returning(state: Dictionary) -> bool:
	for input in state.get("inputs",{}).values():
		if input.get("returning",false): return true
	return false

static func following(state: Dictionary) -> bool:
	for input in state.get("inputs",{}).values():
		if input.get("following",false): return true
	return false

func disengage() -> bool:
	var spider=c.spiderbot
	for operator in spider.sessions:
		if spider.sessions[operator].erase("pilot"):
			spider.mix_inputs()
			return true
	return false

func toggle_return(id: int,s: Dictionary):
	var spider=c.spiderbot
	if disengage() or not can_return(s,spider.actor): return
	var turning=not s.get("cargo",false) and not going_home(s)
	if turning:
		s["turn_back"]=int(s.get("escape_index",0))
		s["return_index"]=0
	var next=0 if s.get("cargo",false) else home_leg(spider.actor.position,return_route(s),int(s.get("return_index",0)))
	spider.sessions[id].pilot={"next":next,"best":INF,"stall":0.0}
	spider.mix_inputs()
	if turning: w.commit()

func toggle_follow(id: int,f: Dictionary):
	var spider=c.spiderbot
	if not spider.controls(id) or disengage() or not can_follow(f): return
	var next=rejoin_leg(spider.actor.position,[ROUTE[-1]]+w.lure.AWAY,int(f.world.lure.get("away_index",0)))
	spider.sessions[id].pilot={"next":next,"best":INF,"stall":0.0,"north":true}
	spider.mix_inputs()

func assist(delta: float,entry: Dictionary,_id: int,bot: Node3D) -> Vector3:
	var f=c.model.data.five_day; var s=f.world.get("preparation",{})
	var pilot=entry.pilot; var north=pilot.get("north",false)
	var route: Array
	var pace=1.
	if north:
		var gap=tail_gap(f,bot.position)
		if not can_follow(f,gap):
			entry.erase("pilot"); return Vector3.ZERO
		# Ease off before the same strict radius used by lure_follow. A
		# deliberate stop for the last walker is not a blocked steering leg.
		pace=clampf((ALARM_RADIUS-1.-gap)/3.,0.,1.)
		if pace<.15: return Vector3.ZERO
		route=w.lure.AWAY.slice(0,recorded(s))
	else:
		if f.event!="D4-02" or not (going_home(s) or s.get("cargo",false)) or s.get("bot_alarm",false):
			entry.erase("pilot"); return Vector3.ZERO
		route=[DOCK] if s.get("cargo",false) else return_route(s)
	if pilot.next<0 or pilot.next>=route.size():
		entry.erase("pilot"); return Vector3.ZERO
	var offset: Vector3=route[pilot.next]-bot.position; offset.y=0
	var distance=offset.length()
	# Only the last leg needs contact precision. At the other waypoints
	# keep the original allowance for turning through the shutter.
	if distance<(.055 if not north and pilot.next==route.size()-1 else .16):
		if pilot.next==route.size()-1:
			entry.erase("pilot")
		else:
			pilot.next+=1; pilot.best=INF; pilot.stall=0.0
		return Vector3.ZERO
	var angle=wrapf(atan2(-offset.x,-offset.z)-bot.rotation.y,-PI,PI)
	if distance<pilot.best-.035:
		pilot.best=distance; pilot.stall=0.0
	elif absf(angle)<.35:
		pilot.stall+=delta
	if pilot.stall>1.25:
		entry.erase("pilot")
		c.send_message(0,"前方有障碍，机器狗已停止沿路线行驶。" if north else "回充路线受阻，已停车。接管后可再按 E。")
		return Vector3.ZERO
	return Vector3(0,-pace if absf(angle)<.12 else 0.0,clampf(angle*5.0,-1,1))

func setup(world):
	w=world; c=w.c
	var g=c.map.get_node("Buildings/HouseA/Gameplay")
	var marker=g.get_node("SpiderDock"); var previous=c.map.to_local(marker.global_position)
	# The relay lives beside the dock in the tree but is screwed onto
	# its RelayMount in space. Record it too so teardown restores both.
	var relay=g.get_node("SpiderbotRoute/duct_relay")
	for node in [marker,g.get_node("Dock"),c.targets.spider_dock,relay]:
		moved.append({"node":node,"transform":node.transform,"visible":node.visible,"approach":node.get_meta("approach") if node.has_meta("approach") else null})
		if node is CollisionObject3D: cradle_layers[node]=node.collision_layer
		for body in node.find_children("*","CollisionObject3D",true,false): cradle_layers[body]=body.collision_layer
		# Move each piece relative to the original marker, never the already moved one.
		var offset=c.map.to_local(node.global_position)-previous
		node.global_position=c.ORIGIN+DOCK+offset
	c.targets.spider_dock.set_meta("approach",g.to_local(c.ORIGIN+DOCK+Vector3(0,.05,1)))
	show_cradle(c.public.get("spiderbot",{}).get("owned",false))
	if c.game.authority:
		var s=c.model.data.spiderbot; var at=Vector3(s.position[0],s.position[1],s.position[2])
		if s.packed or at.distance_to(previous)<.85:
			s.position=[DOCK.x,DOCK.y,DOCK.z]
			if is_instance_valid(c.spiderbot.actor): c.spiderbot.actor.position=DOCK; c.spiderbot.actor.safe=c.ORIGIN+DOCK
	item=Node3D.new(); item.name="ReserveCell"; w.root.add_child(item); item.position=FETCH
	build_cell()
	sound=AudioStreamPlayer3D.new(); w.root.add_child(sound); sound.max_distance=ALARM_RADIUS; sound.unit_size=5; sound.volume_db=-15
	sound.stream=preload("res://assets/rides/patrol/wail.wav"); sound.bus="SFX"; sound.pitch_scale=1.24
	monitor=AudioStreamPlayer.new(); w.root.add_child(monitor)
	monitor.stream=sound.stream; monitor.bus=sound.bus; monitor.pitch_scale=sound.pitch_scale; monitor.volume_db=-13

# The yellow service pack is the same object on the garage floor and
# on the carrier. Orange corners and pole marks read in the low optics.
func build_cell():
	var m=MeshKit.new()
	var rubber=Color("202728"); var ivory=Color("fff1c9")
	m.soft(Vector3(0,.086,0),Vector3(.237,.153,.145),.014,Color.WHITE,m.ORANGE)
	for y in [.013,.149]:
		m.soft(Vector3(0,y,0),Vector3(.248,.025,.157),.013,Color.WHITE,m.RUBBER)
		m.soft(Vector3(0,y+.002,0),Vector3(.249,.005,.158),.014,Color.WHITE,m.IRON)
	for x in [-.093,.093]:
		var top=Vector3(x,.161,0)
		var cap=Color("b43924") if x>0 else Color("bac1ba")
		m.soft(Vector3(x,.083,0),Vector3(.019,.15,.154),.005,Color.WHITE,m.IRON)
		m.turn(top,[Vector2(.021,0),Vector2(.021,.009),Vector2(.018,.015),Vector2(.014,.015),Vector2(.014,.024),Vector2(.012,.026),Vector2(0,.026)],cap,m.PAINT)
		m.rod(top+Vector3.UP*.026,top+Vector3.UP*.03,.009,Color.WHITE,m.ZINC,6)
		m.box(top+Vector3.UP*.0302,Vector3(.013,.001,.003),rubber)
		if x>0: m.box(top+Vector3.UP*.0302,Vector3(.003,.001,.013),rubber)
		for z in [-.055,.055]:
			m.stud(Vector3(x,.162,z),.51,Basis.IDENTITY)
	# Fluted end caps and two keepers straddling the mounting lugs.
	for side in [-1.,1.]:
		for k in range(-3,4):
			m.soft(Vector3(side*.117,.083,.014*k),Vector3(.008,.097,.007),.003,Color("c6a57a"),m.ORANGE)
		for x in [-.093,.093]:
			m.casting(Vector3(x,.043,side*.078),Vector3(.029,.035,.007),.004,m.ZINC)
			m.box(Vector3(x,.042,side*.082),Vector3(.02,.008,.003),rubber)
			m.rod(Vector3(x-.012,.032,.083*side),Vector3(x+.012,.032,.083*side),.004,Color.WHITE,m.COPPER)
		# Recessed, twin ivory bezels. Poles stay on their physical straps
		# when the pack approaches the camera from the other side.
		var z=side*.074
		m.casting(Vector3(0,.084,z),Vector3(.136,.092,.004),.006,m.RUBBER)
		m.casting(Vector3(0,.084,z+side*.0015),Vector3(.129,.087,.003),.004,m.PAINT,ivory)
		for x in [-.093,.093]:
			var paint=Color("c44b2d") if x>0 else rubber
			var face=Basis(Vector3.RIGHT,side*PI*.5)
			m.turn(Vector3(x,.112,.077*side),[Vector2(.014,0),Vector2(.014,.001),Vector2(.012,.002),Vector2(0,.002)],paint,m.PAINT,18,face)
			m.box(Vector3(x,.112,.0791*side),Vector3(.015,.003,.0008),ivory)
			if x>0: m.box(Vector3(x,.112,.0791*side),Vector3(.003,.015,.0008),ivory)
			m.stud(Vector3(x,.076,.077*side),.41,face)
		var hinge=Vector3(side*.057,.165,0)
		m.rod(hinge,hinge+Vector3.UP*.041,.006,Color.WHITE,m.COPPER,14)
		m.rod(hinge-Vector3.BACK*.012,hinge+Vector3.BACK*.012,.011,Color.WHITE,m.ZINC,14)
		m.rod(hinge-Vector3.BACK*.013,hinge+Vector3.BACK*.013,.006,Color.WHITE,m.RUBBER)
		var rim=Vector3(.056*side,.206,0)
		m.rod(rim-Vector3.RIGHT*.006,rim+Vector3.RIGHT*.006,.014,Color.WHITE,m.ZINC,16)
	m.rod(Vector3(-.052,.206,0),Vector3(.052,.206,0),.012,Color.WHITE,m.RUBBER,18)
	for i in range(-4,5):
		m.rod(Vector3(i*.011-.002,.206,0),Vector3(i*.011+.002,.206,0),.0127,rubber,m.PAINT,18)
	var shell=m.mount(item,"CarryPack")
	# One surface, normal and reading direction reversed together. Never
	# mirror the type, or put a second copy into the robot's viewport.
	var stamp=SurfaceTool.new()
	stamp.begin(Mesh.PRIMITIVE_TRIANGLES)
	for side in [-1.,1.]:
		for uv in [Vector2.ZERO,Vector2.RIGHT,Vector2.ONE,Vector2.ZERO,Vector2.ONE,Vector2.DOWN]:
			stamp.set_normal(Vector3.BACK*side)
			stamp.set_uv(uv)
			stamp.add_vertex(Vector3((uv.x-.5)*.123*side,.084+(.5-uv.y)*.082,side*.0773))
	var film=StandardMaterial3D.new()
	film.albedo_texture=preload("res://assets/night_round/sp4.png")
	film.texture_filter=BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	film.texture_repeat=false
	film.roughness=.41
	stamp.set_material(film)
	stamp.commit(shell.mesh)

# The garage gets the cradle with the first robot. Keep the saved marker
# but don't leave a floating relay, an invisible step or a live E target.
func show_cradle(shown: bool):
	if moved.is_empty() or shown==cradle_deployed: return
	cradle_deployed=shown
	for row in moved:
		if is_instance_valid(row.node): row.node.visible=shown and row.visible
	for body in cradle_layers:
		if is_instance_valid(body): body.collision_layer=cradle_layers[body] if shown else 0

func restore():
	show_cradle(true)
	cradle_layers.clear()
	for row in moved:
		if is_instance_valid(row.node):
			row.node.transform=row.transform
			if row.approach!=null: row.node.set_meta("approach",row.approach)
	# During transport the chassis owns the same scene instance, outside
	# the short-lived story root. Retire it before resetting the episode.
	if is_instance_valid(item) and item.get_parent()==c.spiderbot.actor: item.queue_free()
	moved=[]; item=null; sound=null; monitor=null

func robot_action(id: int,action: String) -> bool:
	if w.enabled() and c.model.data.five_day.event=="D4-04": return w.lure.robot_action(id,action)
	if not w.enabled() or c.model.data.five_day.event!="D4-02": return false
	var f=c.model.data.five_day; var s=f.world.preparation; var bot=c.spiderbot.actor
	if not c.spiderbot.controls(id): return true
	if not f.done.has("power"): c.send_message(id,"先接好厨房备用电源。"); return true
	if action=="inspect":
		if s.get("cargo",false) or s.get("lure_tested",false): toggle_return(id,s); return true
		if not can_lift(s,bot):
			if s.get("bot_alarm",false): c.send_message(id,"先让机器狗在侧院试鸣满 3 秒，再按 E 回充。")
			return true
		s["cargo"]=true
		remember_operator(s,"fetch_pilot",id)
		c.spiderbot.mark_action(id,"取回电池"); w.commit(); return true
	if action=="alarm":
		if not alarm_available(s,bot): return true
		s["bot_alarm"]=not s.get("bot_alarm",false)
		if s.bot_alarm: remember_operator(s,"siren_pilot",id)
		else: s.erase("siren_pilot")
		c.spiderbot.mark_action(id,"切换机器狗警报"); w.commit(); return true
	return false

# Automatic unload and task completion can happen after a different
# operator takes over. Only the host's original connection owns the work.
func remember_operator(s: Dictionary,key: String,id: int):
	var owner=str(c.member_tokens.get(id,""))
	if owner.length()==64: s[key]=owner
	else: s.erase(key)

func tick(delta: float):
	var f=c.model.data.five_day
	if f.event!="D4-02": return
	var s=f.world.preparation; var robot=c.model.data.spiderbot; var bot=c.spiderbot.actor
	if not is_instance_valid(bot) or robot.packed or robot.battery<=0:
		s["bot_alarm"]=false
		if robot.packed:
			packed()
		return
	# A human can still unload anywhere within the old reach. Don't
	# interrupt the pilot as soon as the pack crosses that outer radius.
	if s.get("cargo",false) and bot.position.distance_to(DOCK)<.65 and bot.grounded() and not returning(robot):
		s.cargo=false; s.fetch_returned=true; c.model.data.supplies.battery+=1
		if s.has("fetch_pilot"):
			var kit=preload("res://scripts/campaign/physical_items.gd").member_bag(c.model.data,s.fetch_pilot)
			kit["battery"]=int(kit.get("battery",0))+1
			s.erase("fetch_pilot")
		for entry in c.spiderbot.sessions.values(): entry.erase("pilot")
		c.spiderbot.mix_inputs(); w.commit()
	if f.done.has("power") and not s.get("cargo",false):
		var index=int(s.get("route_index",0))
		var reached=yard_progress(bot.position)
		if reached>index:
			s["route_index"]=reached; w.commit()
	if s.get("lure_tested",false) and not f.done.has("lure"):
		var index=int(s.get("escape_index",0))
		var reached=lane_progress(bot.position,index)
		if reached>index:
			# A rider can take back the wheel and record another bend.
			if s.erase("turn_back"):
				s["return_index"]=0
				disengage()
			s["escape_index"]=reached
			if reached==w.lure.AWAY.size(): s["escape_practiced"]=true
			w.commit()
		# Driving back through the shutter by hand also ends recording.
		if not going_home(s) and inside_shutter(bot.position):
			s["turn_back"]=int(s.get("escape_index",0))
			s["return_index"]=0
	if going_home(s):
		var route=return_route(s); var index=int(s.get("return_index",0))
		# Rejoin the return corridor at any bend, but a dock relocation
		# without an inbound leg must not grant the rehearsal.
		if inside_shutter(bot.position):
			index=maxi(index,route.size()-1)
		elif index<route.size()-1 and bot.position.distance_to(DOCK)>.85:
			index=passed_bends(bot.position,route,index)
		if index==route.size()-1 and bot.position.distance_to(DOCK)<.7: index+=1
		s["return_index"]=index
	if s.get("bot_alarm",false):
		robot.battery=maxf(0,robot.battery-delta*ALARM_DRAIN)
		if in_yard(bot.position):
			s["bot_alarm_seconds"]=float(s.get("bot_alarm_seconds",0))+delta
			if s.bot_alarm_seconds>=3 and not s.lure_tested:
				s.lure_tested=true; s.bot_alarm=false; w.commit()

func packed():
	if not w.enabled() or c.model.data.five_day.event!="D4-02": return
	var f=c.model.data.five_day; var s=f.world.preparation
	# Packing is recovery, not a substitute for either physical drive. Reset
	# immediately, including pack/deploy requests arriving in the same frame.
	s["cargo"]=false; s["bot_alarm"]=false
	s.erase("fetch_pilot"); s.erase("siren_pilot")
	for entry in c.spiderbot.sessions.values(): entry.erase("pilot")
	if not f.done.has("lure"):
		s["route_index"]=0; s["bot_alarm_seconds"]=0.0; s.lure_tested=false
		s["escape_index"]=0; s["escape_practiced"]=false; s.erase("turn_back")
		s["return_index"]=0

func guard(task: String) -> String:
	var s=c.model.data.five_day.world.preparation
	if task=="lure":
		if not s.get("lure_tested",false): return "遥控机器狗靠近卷帘，按 E 升起。开到侧院后按 R 试响。"
		if not going_home(s): return "按 E 直接回充，或往北巷开。走过的路，夜里可以循迹。"
		if int(s.get("return_index",0))<return_route(s).size(): return "带机器狗沿原路回到车库。"
		if c.model.data.spiderbot.packed or c.spiderbot.actor.position.distance_to(DOCK)>.85: return "把机器狗驶回充电座。"
	return ""

# The clock and the contextual test switch require the same position.
# An active alarm can always be silenced even after driving out.
func alarm_available(s: Dictionary,bot: Node3D) -> bool:
	return s.get("bot_alarm",false) or (not s.get("cargo",false) and not s.get("lure_tested",false) and in_yard(bot.position))

# Map-space corridors, not a sequence of invisible trigger spheres.
# Crossing the apron off-centre or cutting a corner advances the guide.
func in_yard(at: Vector3) -> bool:
	var offset=at-ROUTE[-1]
	return absf(offset.y)<.8 and absf(offset.x)<=2.5 and offset.z> -1.7 and offset.z<=2.5

func inside_shutter(at: Vector3) -> bool:
	var offset=at-ROUTE[0]
	return absf(offset.y)<.8 and absf(offset.x)<2.0 and offset.z> -1. and offset.z<1.55

func yard_progress(at: Vector3) -> int:
	if in_yard(at): return ROUTE.size()
	var offset=at-ROUTE[1]
	if absf(offset.y)>.8: return 0
	if offset.z> -1.7: return 2
	if absf(offset.x)<2.0 and at.z>=ROUTE[0].z-.85: return 1
	return 0

static func passed_bends(at: Vector3,points: Array,index: int) -> int:
	for i in range(points.size()-2,index-1,-1):
		var corner: Vector3=points[i]
		if absf(at.y-corner.y)>.8: continue
		var next: Vector3=points[i+1]
		var here=Vector2(at.x,at.z)
		var start=Vector2(corner.x,corner.z)
		var end=Vector2(next.x,next.z)
		var on_leg=Geometry2D.get_closest_point_to_segment(here,start,end)
		if here.distance_to(start)<=1.6 or (on_leg.distance_squared_to(start)>.01 and here.distance_to(on_leg)<=2.2):
			return i+1
	return index

# A pilot can leave the camera's view before the last visitor is out.
# Trace the lane back through its bends rather than pointing through walls.
static func back_to_yard(at: Vector3,points: Array) -> Array:
	var leg=passed_bends(at,points,0)
	if leg==0: return []
	var back=points.slice(0,leg)
	if back.size()>1 and at.distance_to(back[-1])<=1.6: back.pop_back()
	back.reverse()
	return back

func at_lane_end(at: Vector3) -> bool:
	var offset=at-w.lure.AWAY[-1]
	return absf(offset.y)<.8 and absf(offset.x)<=2.5 and absf(offset.z)<=2.5

func lane_progress(at: Vector3,index: int) -> int:
	if at_lane_end(at): return w.lure.AWAY.size()
	return passed_bends(at,w.lure.AWAY,index)

# Keep the camera, dial and route strip on the same authoritative leg.
# No additional checkpoint, inventory grant or state lives in the display.
func navigation() -> Dictionary:
	var f=c.public.five_day; var s=f.world.get("preparation",{})
	var bot=c.spiderbot.actor
	var night=f.event=="D4-04"
	var sounding=s.get("bot_alarm",false)
	var auto=following(c.public.spiderbot) if night else returning(c.public.spiderbot)
	var guide={"mode":"road","alarm":sounding,"auto":auto,"night":night}
	if not night and not s.get("fetch_returned",false):
		if s.get("cargo",false):
			guide.cargo=true
			return waypoint(guide,"运送电池" if auto else "送回充电座",[DOCK],0)
		if can_lift(s,bot): return {"mode":"lift","title":"电池就位"}
	if not night and f.done.has("lure"): return {}
	if not night and going_home(s):
		var progress=int(s.get("return_index",0)); var home=return_route(s)
		if progress>=home.size() and c.spiderbot.dock_contact(c.public.spiderbot):
			return {"mode":"home","title":"已停靠","alarm":sounding}
		return waypoint(guide,"自动回充" if auto else "返回车库",home,home_leg(bot.position,home,progress))
	var state=f.world.get("lure",{}) if night else s
	if night and f.done.has("handoff") and not sounding:
		return {"mode":"stay","title":"按 R 恢复鸣笛","alarm":false}
	if (night and f.done.has("outside")) or (not night and s.get("lure_tested",false)):
		var i=int(state.get("away_index" if night else "escape_index",0))
		if night:
			var gap=tail_gap(f,bot.position)
			if gap>=ALARM_RADIUS: return {"mode":"stay","title":"沿原路开回","detail":"队尾听不见鸣笛","alarm":true}
			if gap>=ALARM_RADIUS-2.: return {"mode":"stay","title":"等队尾跟上","alarm":true,"auto":auto,"night":true}
			if i>=w.lure.AWAY.size() and at_lane_end(bot.position): return {"mode":"stay","title":"留在巷尾","alarm":sounding}
		i=rejoin_leg(bot.position,[ROUTE[-1]]+w.lure.AWAY,i)
		guide.recorded=recorded(s)
		var title="沿路线行驶" if auto else "北巷" if night else "录制夜间路线"
		return waypoint(guide,title,w.lure.AWAY,i)
	var index=yard_progress(bot.position)
	if not night and index<2:
		var key=w.reinforcement.DOORS.shutter
		if not c.public.flags.get(key+"_open",false): return {"mode":"shutter","title":"靠近卷帘，按 E 升起","alarm":sounding}
		if w.reinforcement.opening("shutter")<.98: return {"mode":"wait","title":"卷帘上升中","alarm":sounding}
	if night and f.done.has("bot") and index<ROUTE.size():
		var back=back_to_yard(bot.position,[ROUTE[-1]]+w.lure.AWAY)
		if not back.is_empty(): return waypoint(guide,"开回侧院",back,0)
		return waypoint(guide,"开回侧院",ROUTE,index)
	if night and f.done.has("handoff"): return {"mode":"stay","title":"观察侧院监控","alarm":sounding}
	if index>=ROUTE.size():
		if night and f.done.has("bot") and sounding:
			return {"mode":"stay","title":"关闭楼下警报","alarm":true}
		var seconds=float(state.get("bot_sound_seconds" if night else "bot_alarm_seconds",0))
		return {"mode":"test","title":("保持位置" if sounding else "侧院鸣笛" if night else "测试警报"),"alarm":sounding,"elapsed":seconds,"duration":1.5 if night else 3.0}
	return waypoint(guide,"驶出车库" if index<2 else ("侧院鸣笛" if night else "侧院试鸣"),ROUTE,index)

func waypoint(guide: Dictionary,title: String,points: Array,progress: int) -> Dictionary:
	guide.title=title
	guide.index=mini(progress,points.size()-1)
	guide.points=points
	guide.target=points[guide.index]
	return guide

func visuals():
	if is_instance_valid(monitor) and is_instance_valid(sound): update_alarm()
	if not is_instance_valid(item): return
	var f=c.public.five_day; var s=f.world.get("preparation",{}); var active=f.event=="D4-02" and s.get("stock_received",false)
	item.visible=active and not s.get("fetch_returned",false)
	# The remote can advance a physics frame between visual updates. Clip
	# the cell into the vehicle's transform instead of chasing its last pose.
	var latched=s.get("cargo",false) and is_instance_valid(c.spiderbot.actor)
	var parent=c.spiderbot.actor if latched else w.root
	if item.get_parent()!=parent:
		item.reparent(parent,false)
		item.position=Walker.CELL_SEAT if latched else FETCH
	if is_instance_valid(c.spiderbot.actor):
		c.spiderbot.actor.gait.sounding(s.get("bot_alarm",false),float(c.public.total_time))

func update_alarm():
	var s=c.public.five_day.world.get("preparation",{})
	var device=c.public.spiderbot
	var ringing=s.get("bot_alarm",false) and is_instance_valid(c.spiderbot.actor) and not device.packed and not device.get("destroyed",false) and device.battery>0
	var remote=ringing and c.spiderbot.viewing() and is_instance_valid(c.spiderbot.console) and c.spiderbot.console.live
	# The human listener stays upstairs. Route a single copy to the live
	# receiver instead of attenuating it over the distance to the alley.
	if remote:
		if not monitor.playing: monitor.play(sound.get_playback_position() if sound.playing else 0.)
		if sound.playing: sound.stop()
	elif ringing:
		sound.global_position=c.spiderbot.actor.global_position
		if not sound.playing: sound.play(monitor.get_playback_position() if monitor.playing else 0.)
		if monitor.playing: monitor.stop()
	else:
		if monitor.playing: monitor.stop()
		if sound.playing: sound.stop()
