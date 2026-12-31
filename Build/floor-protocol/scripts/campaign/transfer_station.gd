extends "res://scripts/campaign/field_hardware.gd"
## The yellow line, on-duty staff, desk equipment and moving door have
## separate physical sources. Left click frames a close-up; E works in the room.
const Signs=preload("res://scripts/campaign/station_signs.gd")
const Items=preload("res://scripts/campaign/physical_items.gd")
const Wayfinding=preload("res://scripts/campaign/scene_wayfinding.gd")
const KEYS=["five_evac_receiver","five_evac_phone","five_evac_terminal","five_evac_medic","five_evac_train"]
const SHOW=["route","medical"]
const ACT={"batch":"出示检修图","route":"出示检修图","terminal":"核对车次","medical":"递交伤情卡","train":"开门"}
var release=preload("res://scripts/campaign/platform_release.gd").new()
var handing=""
var deadline=0.
var previous_done={}
var _owner: WeakRef
var e:
	get: return _owner.get_ref()
var desk: Vector3
var lamps={}
var desk_light: OmniLight3D
var shots={}
var badge: Label3D
var section: Label3D
var turnout: Label3D
var carriage: Label3D
var destination: Label3D
var code: Label3D
var train_tag: Node3D
var tracks
var route_marks=[]
var gallery_details=[]
var plate_lamps=[]
var ceiling=[]
var line: AudioStreamPlayer3D
var receiver_light: StandardMaterial3D
var bell_at=-1.
var handset_phase=""
const STEMS={
	"incoming":preload("res://assets/five-day/authored/platform-incoming.wav"),
	"returned":preload("res://assets/after_hours/clipper_return.wav"),
	"accepted":preload("res://assets/five-day/authored/platform-accepted.wav"),
	"redial":preload("res://assets/five-day/authored/platform-redial.wav"),
	"reply":preload("res://assets/five-day/authored/platform-reply.wav")
}
var train_arrow: Label3D
var query=preload("res://scripts/campaign/query_console.gd").new()

func build(owner,origin: Vector3):
	_owner=weakref(owner)
	e.props.add_child(self)
	desk=origin
	if not e.Space.active(e.c): approach_lights()
	tracks=preload("res://scripts/campaign/platform_tracks.gd").new()
	add_child(tracks)
	tracks.install(e,desk)
	build_counter()
	build_plate()

func direction(at: Vector3,yaw: float,key: int):
	var sign=mount(self,at,yaw)
	plate(sign,Vector3.ZERO,Vector3(2.12,.62,.061),INK)
	Signs.fit(sign,key,Vector3(0,0,.035),Vector2(2.032,.535))
	lit(plate(sign,Vector3(0,.322,.064),Vector3(1.83,.021,.091),PAPER),PAPER)
	light(sign,Vector3(0,.368,.487),Color("fff2dd"),.52,3.2)
	return sign

func approach_lights():
	# Wall positions measured in the original maintenance tunnel and at
	# the foot of the public stair. No barricades or waypoint colliders.
	gallery_details.append(direction(Vector3(-31.297,-7.63,-55.53),PI*.5,Signs.RECEPTION))
	direction(Vector3(-30,-7.63,-75.227),0.,Signs.STAIRS)
	direction(Vector3(-3.66,-3.54,-73.7),-PI*.5,Signs.PLATFORM)
	Signs.fit(self,Signs.NORTH_TURN,Vector3(-3.624,-3.54,-73.7),Vector2(2.044,.413),PI*.5)

	for side in [-1,1]:
		plate(self,Vector3(-3.66,-2.31,-73.7+side*.91),Vector3(.044,1.86,.044),CAST)

	# Two independent wall runs. End the conduit on its own tile face,
	# not in the opening where the passage doglegs towards the steps.
	for spec in [[Vector3(-23.45,-9.3055,-54.108),PI,9.916],[Vector3(-31.392,-9.3055,-65.249),PI*.5,15.982]]:
		var root=mount(self,spec[0],spec[1])
		if spec[1]==PI: gallery_details.append(root)
		var length=spec[2]
		plate(root,Vector3(0,.75,0),Vector3(length,.145,.018),TEAL)
		plate(root,Vector3(0,.69,.011),Vector3(length,.014,.007),GOLD)
		for y in [2.33,2.43]:
			plate(root,Vector3(0,y,.049),Vector3(length,.041,.052),CAST)
		for side in [-1,1]:
			plate(root,Vector3(side*length*.5,2.38,.038),Vector3(.085,.184,.096),CAST)
			plate(root,Vector3(side*length*.5,.75,.008),Vector3(.028,.151,.024),TRIM)
		for i in 5:
			var x=length*(.4-.2*i)
			plate(root,Vector3(x,2.38,.08),Vector3(.052,.216,.035),TRIM)
			var rim=mount(root,Vector3(x,.75,.018))
			for side in [-1,1]:
				plate(rim,Vector3(0,.026*side,0),Vector3(.036,.082,.012),PAPER).rotation.z=side*.82
			var floor_tag=mount(root,Vector3(x,.195,.048))
			plate(floor_tag,Vector3.ZERO,Vector3(.416,.127,.06),INK)
			route_marks.append(lit(plate(floor_tag,Vector3(0,0,.032),Vector3(.37,.075,.023),PAINT),GOLD))
			if i%2==0:
				light(floor_tag,Vector3(0,.038,.31),Color("ffad53"),.29,1.91)
	for at in [Vector3(-29.99,-6.64,-57.25),Vector3(-29.99,-6.64,-70.75)]:
		var lintel=mount(self,at)
		if at.z> -60.: gallery_details.append(lintel)
		for side in [-1,1]:
			plate(lintel,Vector3(1.348*side,-1.15,0),Vector3(.064,2.97,.27),CAST)
			for i in 4:
				plate(lintel,Vector3(1.344*side,-1.25+i*.15,.14),Vector3(.078,.09,.014),PAINT)
		plate(lintel,Vector3.ZERO,Vector3(2.7,.22,.32),CAST)
		lit(plate(lintel,Vector3(0,-.111,.036),Vector3(1.2,.012,.119),PAPER),GREEN)
		light(lintel,Vector3(0,-.27,.08),Color("9bd8cb"),.49,3.59)
	light(self,Vector3(10.97,-7.86,-72.52),Color("fed191"),.54,3.4)

func build_counter():
	var root=e.counter
	query.install(self,root,e.signs.terminal_screen)
	for key in ["five_evac_phone","five_evac_receiver","five_evac_medic","five_evac_terminal"]:
		var spot=root.to_local(e.c.targets[key].global_position)
		var pad=mount(root,Vector3(spot.x,2.18,-.211))
		plate(pad,Vector3(0,0,-.009),Vector3(.562,.102,.016),INK)
		lamps[key]=lit(plate(pad,Vector3.ZERO,Vector3(.516,.054,.017),CAST),GOLD)
	desk_light=light(root,Vector3.ZERO,Color("ffc471"),0.,.96)
	desk_light.light_specular=.16
	var stand=mount(root,Vector3(-.76,0,.018))
	plate(stand,Vector3(0,1.,0),Vector3(.023,.42,.027),TRIM)
	plate(stand,Vector3(0,1.265,0),Vector3(.425,.467,.039),INK)
	Wayfinding.enamel(stand,Vector3(0,1.265,.021),Vector3(.39,.43,.011),Wayfinding.TRANSIT)
	Signs.fit(stand,Signs.DUTY,Vector3(0,1.433,.03),Vector2(.239,.088))
	badge=print_on(stand,Vector3(0,1.352,.03),"",.063)
	turnout=print_on(stand,Vector3(0,1.278,.03),"",.04)
	plate(stand,Vector3(0,1.151,.028),Vector3(.38,.133,.006),PAPER)
	section=print_on(stand,Vector3(0,1.151,.032),"",.087,INK)
	var stand_med=mount(root,Vector3(.748,0,.018))
	plate(stand_med,Vector3(0,.944,0),Vector3(.028,.32,.026),TRIM)
	plate(stand_med,Vector3(0,1.151,0),Vector3(.405,.168,.04),INK)
	Signs.fit(stand_med,Signs.MEDICAL,Vector3(0,1.151,.022),Vector2(.383,.14))
	# The original desktop phone and CRT are in the same shot, without
	# drawing a second copy of the transcript on top of them.
	line=AudioStreamPlayer3D.new(); root.add_child(line)
	line.position=Vector3(-1.18,1.,-.28); line.unit_size=2.; line.max_distance=7.
	line.bus="SFX"; line.volume_db=-7.
	var directory=mount(root,Vector3(-1.2,.827,-.035))
	directory.rotation.x=-.52
	plate(directory,Vector3.ZERO,Vector3(.349,.073,.013),INK)
	Signs.fit(directory,Signs.PHONE,Vector3(.028,0,.01),Vector2(.262,.051))
	receiver_light=lit(plate(directory,Vector3(-.12,.0,.012),Vector3(.022,.017,.014),WIRE),GOLD)
	light(root,Vector3(-1.33,1.14,.23),Color("ffd29e"),.055,1.16)
	light(root,Vector3(1.2,1.02,.208),Color("87efcc"),.044,.91)
	if not tracks.tiles:
		for side in [-1,1]:
			var stop=mount(root,Vector3(side*2.12,0,2.21))
			plate(stop,Vector3(0,.028,0),Vector3(.2,.05,.21),INK)
			plate(stop,Vector3(0,.331,0),Vector3(.068,.61,.068),CAST)
			lit(plate(stop,Vector3(0,.665,0),Vector3(.081,.126,.081),PAINT),GOLD)
			light(stop,Vector3(0,.67,.2),Color("ffb960"),.11,1.53)
		for i in 26:
			lit(plate(root,Vector3(-2.+i*.16,.009,2.21),Vector3(.115,.004,.13),GOLD),GOLD).emission_energy_multiplier=.43
	shots.five_evac_receiver=[Vector3(-.484,1.442,1.23),Vector3(-.478,1.382,-.046),39.]
	shots.five_evac_medic=[Vector3(.552,1.428,1.33),Vector3(.469,1.329,-.087),40.]
	shots.five_evac_phone=[Vector3(-1.285,1.371,.207),Vector3(-1.198,.84,-.223),40.]
	shots.five_evac_terminal=[Vector3(1.4,1.124,.824),Vector3(1.2,1.04,-.12),26.]

func build_plate():
	var start=e.entry
	# The outer skin of the left sliding door is the reference, not a
	# billboard over the doorway. Follow that same leaf as the train opens.
	for leaf in e.train_doors:
		if not leaf.boarding or leaf.side>0: continue
		var b: AABB=leaf.node.global_transform*leaf.node.mesh.get_aabb()
		start=Vector3(b.get_center().x-e.c.ORIGIN.x,e.entry.y,b.end.z-e.c.ORIGIN.z+.023)
		train_tag=mount(e.train_frame,start)
		train_tag.reparent(leaf.node,true)
		break
	if not is_instance_valid(train_tag):
		push_error("Transfer station: missing left boarding leaf")
		return
	plate(train_tag,Vector3(0,1.309,0),Vector3(.495,.266,.027),INK)
	Wayfinding.enamel(train_tag,Vector3(0,1.309,.016),Vector3(.466,.236,.011),Wayfinding.TRANSIT)
	carriage=print_on(train_tag,Vector3(-.054,1.354,.024),"",.068)
	destination=print_on(train_tag,Vector3(-.054,1.254,.024),"",.053)
	plate(train_tag,Vector3(.171,1.309,.024),Vector3(.106,.23,.006),PAPER)
	code=print_on(train_tag,Vector3(.171,1.308,.031),"",.083,INK)
	plate(train_tag,Vector3(0,1.163,.013),Vector3(.388,.035,.014),INK)
	for i in 6:
		var segment=plate(train_tag,Vector3((i-2.5)*.062,1.163,.022),Vector3(.057,.019,.012),CAST)
		plate_lamps.append(lit(segment,GOLD))
	light(train_tag,Vector3(.09,1.59,.228),Color("b6ded5"),.165,1.19)
	var target=e.c.targets.five_evac_train
	# Project the same small plate to the passenger face of the glazing.
	# Both selection rays still hit the same leaf-mounted target. Nothing
	# ignores solid walls, other panes or the boarding interlock.
	var compact=e.Space.active(e.c)
	var projection=0. if compact else maxf(0.,e.Station.Screens.EDGE+.133-(start.z+.2855))
	var hit=target.get_child(0)
	hit.shape.size=Vector3(.62,.48,.269+projection)
	hit.position.z=projection*.5
	target.position=start+Vector3(0,1.309,.151)
	shots.five_evac_train=[Vector3(0,1.345,.65 if compact else 1.12),Vector3(0,1.31,0),31. if compact else 18.6]
	if not compact:
		release.install(self,e.w.false_platform.architecture.screens)
		# Keep the original target/approach for navigation. Project both keys
		# and the optional close-up onto the passenger side of the glazing.
		hit.shape.size=Vector3(1.77,1.094,.084)
		hit.position=Vector3(e.entry.x-start.x,-.062,e.Station.Screens.EDGE+.148-target.position.z)
	if compact:
		var stop=mount(e.train_frame,e.entry+Vector3(0,2.37,.09))
		plate(stop,Vector3.ZERO,Vector3(1.285,.24,.087),INK)
		train_arrow=print_on(stop,Vector3(0,0,.048),"",.113,GOLD)
	else:
		var skin=mount(e.train_frame,e.entry+Vector3.FORWARD*.139)
		var livery=e.Station.Mason.new()
		livery.rolling_stock()
		livery.end_lamps(skin,e.interior.get_center().z-skin.position.z)
		livery.mount(skin,"SevenLocal",1,0.)
		print_on(skin,Vector3(-.877,2.725,.084),"07",.222,INK)
		train_arrow=print_on(skin,Vector3(.188,2.726,.082),"",.184,GOLD)
		light(skin,Vector3(0,2.648,.661),Color("ffdb97"),.32,2.31)
	for side in [-1,1]:
		var at=Vector3(.735*side,0,.09) if compact else Vector3(.895*side,0,-.097)
		var post=mount(e.train_frame,e.entry+at)
		if compact: plate(post,Vector3(0,1.11,-.066),Vector3(.055,2.22,.158),CAST)
		lit(plate(post,Vector3(0,1.11,.014),Vector3(.022,2.19,.012),PAINT),GOLD)
		light(post,Vector3(0,1.987,.454),Color("ffdfba"),.45,2.8)
	var bay=e.interior.get_center()
	var fixtures=preload("res://scripts/campaign/line_fittings.gd").pendants(e.train_frame,Vector3(bay.x,e.entry.y,bay.z),e.pa_speaker)
	for pair in fixtures:
		var bulb=light(pair,Vector3(0,-.198,0),Color("c4e3d7"),.78,3.92)
		ceiling.append({"strip":pair.material_override,"bulb":bulb})

func listen(phase: String):
	if phase==handset_phase: return
	handset_phase=phase
	line.stop()
	if not STEMS.has(phase): return
	line.stream=STEMS[phase]
	line.pitch_scale=.88 if phase in ["incoming","accepted"] else 1.
	line.play()

func telephone(f: Dictionary,t: float):
	var stage=e.Call.phase(f,t)
	var held=e.c.modal_key=="five_evac_record" and e.record_key=="five_evac_phone" and e.c.panel.visible
	var ringing=stage=="incoming" and not held
	receiver_light.emission_energy_multiplier=.08 if stage.is_empty() or f.done.has("answer") else 1.2 if not ringing else 1.8+sin(t*8.)
	if held: return
	if handset_phase!="":
		listen("")
		bell_at=t+5.
	if not ringing:
		bell_at=-1.
		if line.playing: line.stop()
	elif t>=bell_at and not e.c.paused and is_instance_valid(e.c.game.local_player) and e.c.game.local_player.global_position.distance_to(line.global_position)<6.8:
		line.stream=preload("res://assets/five-day/authored/supper-ring.wav")
		line.pitch_scale=1.12; line.play()
		bell_at=t+6.5

static func counter_key(f: Dictionary) -> String:
	if f.event!="E-02" or f.done.has("medical"): return ""
	if not f.done.has("route"): return "five_evac_receiver"
	if not f.done.has("answer"): return "five_evac_phone"
	return "five_evac_medic" if f.done.has("terminal") else "five_evac_terminal"

func light_counter(f: Dictionary,t: float):
	# One pool of light, not a row of completed checks. Both the badge
	# and the drawing belong to the same person at the same window.
	var key=counter_key(f)
	for bay in lamps:
		lamps[bay].emission_energy_multiplier=1.65+.35*sin(t*3.) if bay==key else 0.
	desk_light.visible=not key.is_empty()
	if desk_light.visible:
		desk_light.position=e.counter.to_local(e.c.targets[key].global_position)+Vector3(0,.19,.32)
		desk_light.light_energy=.4+.075*sin(t*3.)

func sync(f: Dictionary,s: Dictionary):
	if s.get("sources",{}).is_empty(): return
	var r=s.sources
	var t=float(e.c.public.total_time)
	telephone(f,t)
	release.sync(e,f,s,t)
	if f.event=="E-02":
		if not previous_done.is_empty() and not s.get("boarded",false):
			for key in ["route","answer","medical"]:
				if f.done.has(key) and not previous_done.has(key):
					var cue={"route":"desk_paper","answer":"handset","medical":"desk_pen"}[key]
					e.c.game.sound.spatial(cue,e.counter.global_position+Vector3.UP,-8)
		if previous_done.size()!=f.done.size(): previous_done=f.done.duplicate()
		if not handing.is_empty(): pass_paper(t)
	else:
		previous_done.clear()
		handing=""
	for i in route_marks.size():
		route_marks[i].emission_energy_multiplier=.31+.99*maxf(0.,1.-absf(fmod(t*3.,12.)-i-1.))
	tracks.sync(e,f,s,t)
	light_counter(f,t)
	query.sync(r.terminal,f.done.has("terminal"))
	badge.text=r.staff.credential
	turnout.text="%s    /    第 %s 批"%[r.staff.time,r.staff.batch]
	section.text=r.entrance.section
	if not is_instance_valid(train_tag): return
	carriage.text=r.plate.car
	destination.text=r.plate.destination
	code.text=r.plate.carriage
	var boarded=s.get("boarded",false)
	var go=e.Checks.boarding_cleared(f)
	var alarm=s.has("knock_at") and t-float(s.knock_at)<1.25 and not f.done.has("train")
	for bulb in plate_lamps:
		bulb.emission=GREEN if go else WIRE if alarm else GOLD
		bulb.emission_energy_multiplier=1.42 if f.done.has("terminal") else .09
	# The door number and the carriage number are different in B10.
	# Do not invite boarding before both interlocks have released.
	var can_enter=go and not boarded and e.door_open>=.99
	if e.Space.active(e.c):
		train_arrow.modulate=GREEN if can_enter else GOLD
		train_arrow.text="已发车" if boarded else "请 登 车" if can_enter else "开门中" if go else "核验中    /    "+str(r.plate.carriage)
	elif boarded:
		train_arrow.modulate=GOLD
		train_arrow.text="已发车" if e.train_frame.position.x>0. else "关门中" if e.door_open>0. else "即将发车"
	else:
		train_arrow.modulate=GREEN if can_enter else GOLD
		var phase="请登车" if can_enter else "开门中" if go else "核验中"
		if not go and f.done.has("terminal"):
			phase="等医护" if f.done.has("train") else "门内有人" if alarm else "换车中" if s.get("junction",{}).get("delay",0.)>0. else "先看车内"
		train_arrow.text="%s车厢 · %s"%[r.plate.carriage,phase]
	var target=e.c.targets.five_evac_train
	var at=train_tag.to_global(Vector3(0,1.309,.151))
	if not target.global_position.is_equal_approx(at): target.global_position=at

func on_site() -> bool:
	var f=e.c.public.get("five_day",{})
	return f.get("event","")=="E-02" and not f.world.get("evacuation",{}).get("boarded",false)

# The packed originals stay in the same physical case even after the
# crossing. After a drop there is no teammate holding them.
func recover_case() -> String:
	if not on_site(): return ""
	var f=e.c.public.five_day
	var cargo=f.world.evacuation.get("route",{}).get("cargo",{})
	if cargo.get("mode","")!="ground": return ""
	if not f.done.has("route") and f.world.get("reserve",{}).get("gear",{}).get("blueprint",false):
		return "捡回工具箱，检修图在里面"
	if f.done.has("medical") and f.done.has("train") and not e.case_aboard(cargo): return "捡回工具箱带上车"
	return ""

func next_step() -> String:
	var c=e.c
	if not on_site() or not is_instance_valid(c.game.local_player): return ""
	var recovery=recover_case()
	if not recovery.is_empty(): return recovery
	var at=c.game.local_player.global_position-c.ORIGIN
	var f=c.public.five_day
	if not f.done.has("batch") and not e.Space.active(c):
		if at.z> -58.: return "沿黄灯直走，尽头右转"
		if at.x< -20.: return "前方右转，上楼去站台" if at.z> -72. else "沿台阶上楼"
		if at.x<8.: return "穿过站厅，下楼去站台"
		if at.x<16.: return "找黄线后的接应员"
	var trip=f.world.evacuation
	if not f.done.has("medical"):
		if not f.done.has("route") or f.done.has("terminal"):
			var item="blueprint" if not f.done.has("route") else "medical_record"
			var p=c.game.local_player
			if not Items.loose(c.public,p.peer_id,item,p.global_position).is_empty():
				return "捡回检修图" if item=="blueprint" else "捡回伤情卡"
			if f.done.has("terminal") and p.global_position.distance_to(e.counter.global_position)<4.:
				var wait=e.medical_wait(f,trip.get("live",{}).values())
				if not wait.is_empty(): return wait
			if c.game.players.size()>1 and int(Items.owned(c.public,p.peer_id).get(item,0))==0:
				return holder_hint(item)
		return e.w.Rules.objective(c.public,c.game.local_player.peer_id)
	if not f.done.has("train"):
		if not e.Space.active(c) and at.x<e.entry.x-4.: return "沿黄线去 07 号门"
		if trip.get("junction",{}).get("delay",0.)>0.: return "等下一班停稳"
		if e.Space.active(c): return "先看车内，有异常就等下一班"
		if trip.has("knock_at"): return "换到没有掌印的那一侧"
		return "有异常就等下一班，空车按无掌印的一侧"
	var pending=e.journey.guard("board",trip)
	if not pending.is_empty(): return pending
	if e.door_open<.99: return "等车门打开"
	if e.interior.has_point(at): return "等同伴上车" if c.game.players.size()>1 else "等车门关闭"
	return "带上工具箱走进车厢" if e.route.carrying(c.public,c.game.local_player.peer_id) else "走进亮灯的车门"

func document(task: String) -> String:
	if task=="batch": task="route"
	return Items.REQUIRED.get("E-02/"+task,"") if task in SHOW else ""

func verb(task: String) -> String:
	if task=="train" and not e.Space.active(e.c):
		var side=release.side_at(e,e.c.game.local_player)
		return "按左边开门键" if side<0 else "按右边开门键" if side>0 else ""
	return ACT.get(task,"")

# A loose sheet, a packed case and another player's hand need different
# actions. Only an explicit E changes the local route, never the ledger.
func missing_document(task: Dictionary,item: String,locate:=false) -> String:
	var c=e.c; var p=c.game.local_player
	var title="检修图" if item=="blueprint" else "伤情卡"
	var packed=recover_case() if item=="blueprint" else ""
	if not packed.is_empty(): return packed
	if not Items.loose(c.public,p.peer_id,item,p.global_position).is_empty():
		if not locate: return "[ E ] 查找掉落的"+title
		c.handbook.track_work({"route":e.w.physical_key(task.station),"tracked":false})
		return "跟着标记捡回"+title
	return holder_hint(item)

func holder_hint(item: String) -> String:
	var c=e.c; var p=c.game.local_player
	for id in c.game.players:
		if id!=p.peer_id and int(Items.owned(c.public,id).get(item,0))>0:
			var who=c.game.players[id].name_tag.left(8)
			return "让%s来出示检修图"%who if item=="blueprint" else "让%s来交伤情卡"%who
	return "先找回检修图" if item=="blueprint" else "先找回伤情卡"

func hint(key: String) -> String:
	if key not in KEYS or not on_site(): return ""
	var c=e.c
	if key=="five_evac_phone":
		if c.public.five_day.done.has("answer"): return ""
		match e.Call.phase(c.public.five_day,c.public.total_time):
			"incoming": return "[ E ] 接起电话"
			"accepted","returned": return "[ E ] 拿起听筒回拨"
			"reply","redial": return "[ E ] 听社区回电"
			_: return ""
	if key=="five_evac_train" and e.journey.choosing(c.public.five_day):
		if c.public.five_day.world.evacuation.junction.delay>0.: return "等下一班停稳"
		var open=verb("train")
		return ("瞄准一侧开门键" if open.is_empty() else "[ E ] "+open)+"   [ 左键 ] 等下一班"
	var action=e.w.interaction.primary(key)
	if action.is_empty():
		if key=="five_evac_terminal" and c.public.five_day.done.has("terminal"): return "[ 左键 ] 查看车次"
		return ""
	var id=str(action.id)
	var item=document(id)
	var p=c.game.local_player
	if not item.is_empty():
		if not handing.is_empty(): return "正在递交伤情卡…" if handing=="medical" else "正在出示检修图…"
		if int(Items.owned(c.public,p.peer_id).get(item,0))==0:
			return missing_document(action,item)
		if id=="medical":
			var wait=e.medical_wait(c.public.five_day,c.public.five_day.world.evacuation.get("live",{}).values())
			if not wait.is_empty(): return wait
		if p.inventory.busy(p): return "等手稳住"
	return "[ E ] "+verb(id)

# One press covers drawing and handing over a real document. Wait for
# the replicated equip, not a guessed animation length. Turning away or
# losing the item cancels the gesture; the host still checks every step.
func pass_paper(now: float):
	var c=e.c
	var p=c.game.local_player
	var key="five_evac_medic" if handing=="medical" else "five_evac_receiver"
	if now>deadline or not Items.live(p) or c.panel.visible or c.paused or c.aim()!=key:
		handing=""
		return
	var task=e.w.interaction.primary(key)
	if handing=="batch":
		if task.get("id")=="batch": return
		handing=""
		if task.get("id")=="route": use(task)
		return
	if task.get("id")!=handing:
		handing=""
		return
	if p.inventory.equipped!=document(handing) or p.inventory.busy(p): return
	handing=""
	c.request("five_act","E-02/"+task.id,task.station)

func use(task: Dictionary):
	var c=e.c; var p=c.game.local_player
	if not handing.is_empty(): return
	var item=document(task.id)
	if not item.is_empty():
		if int(Items.owned(c.public,p.peer_id).get(item,0))<=0:
			c.message(missing_document(task,item,true),4.)
			return
		if task.id=="medical":
			var wait=e.medical_wait(c.public.five_day,c.public.five_day.world.evacuation.get("live",{}).values())
			if not wait.is_empty():
				c.message(wait)
				return
		if p.inventory.busy(p):
			c.message("等手稳住再递交")
			return
		if task.id!="batch" and p.inventory.equipped!=item:
			handing=task.id
			deadline=float(c.public.total_time)+2.
			c.request("equip_item",item)
			return
	if task.id=="batch":
		handing="batch"
		deadline=float(c.public.total_time)+2.
	c.request("five_act","E-02/"+task.id,task.station)

func input(code_value: int) -> bool:
	if not on_site() or code_value not in [KEY_E,MOUSE_BUTTON_LEFT]: return false
	var c=e.c
	var key=c.aim()
	if key not in KEYS: return false
	if key=="five_evac_train" and e.journey.train_input(code_value): return true
	if key=="five_evac_phone":
		if e.Call.phase(c.public.five_day,c.public.total_time)=="":
			c.message("先给接应员看检修图")
			return true
		if c.public.five_day.done.has("answer") and code_value!=MOUSE_BUTTON_LEFT:
			c.message(next_step())
			return true
	if code_value==MOUSE_BUTTON_LEFT or key=="five_evac_phone":
		e.record_key=key
		c.open_panel("five_evac_record")
	else:
		var task=e.w.interaction.primary(key)
		if not task.is_empty(): use(task)
		else: c.message(next_step())
	return true
