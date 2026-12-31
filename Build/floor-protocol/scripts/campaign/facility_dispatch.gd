extends "res://scripts/campaign/safe07_landing.gd"
## A live landing, not a cutscene. The visitor stands inside the real car.
## Keep the original interaction volume against the face of the rebuilt reader.
var intake=preload("res://scripts/campaign/dispatch_intake.gd").new()
var slot=[]
var shutter: MeshInstance3D
const Tape=preload("res://scripts/campaign/safe07_echo_tape.gd")
const Signals=preload("res://scripts/facility_signals.gd")
const BRASS=Color("ad8962")
const PULL_SHUT=1.57
const JAM=2.25
const RULE_MARKS={
	"bell":Rect2i(630,212,622,205),"light":Rect2i(630,422,622,204),
	"quiet":Rect2i(630,630,622,204),"crouch":Rect2i(630,840,622,202)
}
const Fault=preload("res://scripts/campaign/safe07_fault.gd")
var fault=Fault.new()
var echo_time=-1.
var serving_arrival=false
var mirror_body: Node3D
var chapter
var sign: Vfd
var status=""
var beam: OmniLight3D
var inside: OmniLight3D
var rear: OmniLight3D
var visitor={}
var elapsed=-1.
var tag: Vfd
var pocket
var seams=[]
var path_legs=[]
enum Track { DARK, OFFLOAD, RETURN, HALL, BOARD }
var last_track=-1
var icons={}
var placard: Node3D
var working=false
var contact: Dictionary
var old_contact: Vector3
var old_aperture: BoxShape3D

func build(c,arriving_car: Car=null):
	chapter=c
	name="LiftDispatch"
	position=Car.LANDING; rotation.y=PI
	var world=c.game.world
	build_frame(world,false,arriving_car)
	# Flush face over the existing interactive call box, never a second ray.
	var panel=mount(self,Vector3(-2.35,1.29,.193))
	plate(panel,Vector3(0,0,-.006),Vector3(1.026,1.356,.08),INK)
	plate(panel,Vector3(0,.023,.036),Vector3(.917,1.16,.016),CAST)
	plate(panel,Vector3(0,.277,.054),Vector3(.92,.564,.026),INK)
	Press.face(panel,Vector3(0,.277,.069),Vector2(.914,.557),Car.READER,Car.ANNUNCIATOR,Basis.IDENTITY,.28)
	sign=Vfd.fit(panel,Vector3(0,.358,.074),Vector2(.665,.154),"电梯断电",STOP)
	tag=Vfd.fit(panel,Vector3(0,.177,.074),Vector2(.47,.111),"备用配电   /   B",PAPER)
	# A brass intake instead of a second "confirm" button. The six cells
	# fill with the actual hold and empty again if the carrier looks away.
	plate(panel,Vector3(-.18,-.26,.087),Vector3(.428,.156,.09),BRASS)
	plate(panel,Vector3(-.18,-.26,.138),Vector3(.386,.11,.032),INK)
	shutter=plate(panel,Vector3(-.18,-.303,.16),Vector3(.366,.081,.029),TRIM)
	Press.face(panel,Vector3(.211,-.474,.055),Vector2(.397,.129),"service03",Press.office(3))
	for i in 6:
		var cell=plate(panel,Vector3(-.345+i*.066,-.124,.067),Vector3(.051,.03,.025),INK)
		slot.append(lit(cell,INK))
	world.tube(Vector3(.192,-.298,.048),Vector3(.192,-.298,.107),.131,world.mats.brass,panel)
	world.tube(Vector3(.192,-.298,.107),Vector3(.192,-.298,.121),.102,world.mats.black,panel)
	for side in [-1,1]:
		plate(panel,Vector3(.192+side*.03,-.302,.133),Vector3(.014,.085,.012),PAPER).rotation.z=side*.72
	# A stripe leads back to the real double doors. No fake interaction area.
	for i in 6:
		var leg=mount(self,Vector3(0,.015,.86+i*1.17),-PI*.5)
		leg.hide()
		path_legs.append(leg)
		seams.append(Car.tread(leg,Vector3.ZERO,.49,PI*.5))
	beam=light(self,Vector3(-.72,2.13,1.22),STOP,.62,3.43)
	inside=light(self,Vector3(.23,1.78,.22),Color("91ceff"),0.,1.8)
	cabin.install(world,badge_frames,c)
	contact=world.targets.exit
	contact.area.get_node("Terminal").hide()
	old_contact=contact.area.global_position
	var aperture=contact.area.get_child(0)
	old_aperture=aperture.shape
	aperture.shape=BoxShape3D.new()
	aperture.shape.size=Vector3(1.,1.2,.3)
	contact.position=panel.to_global(Vector3(0,0,.085))
	contact.area.global_position=contact.position
	add_child(fault); fault.install(c)
	intake.install(panel,self)
	for key in Signals.PATHS: icons[key]=Signals.icon(key)
	# Start shut. A saved or reconnecting party never gets a flash of
	# the impostor before the authoritative facility clock arrives.
	pocket=mount(self,Vector3(0,.003,-.86))
	pocket.hide()
	update_sign({})
	inside.hide()
	set_process(true)

func detach():
	update_mirror(false)
	intake.standby()
	if not contact.is_empty():
		contact.position=old_contact
		contact.area.global_position=old_contact
		contact.area.get_child(0).shape=old_aperture
		contact.area.get_node("Terminal").show()
		contact={}
	cabin.detach()
	stop.collision_layer=0

func post_rules(rules: Array):
	placard=mount(self,Vector3(2.43,1.535,.226))
	for height in [-.462,.462]:
		plate(placard,Vector3(0,height,-.049),Vector3(1.03,.091,.061),TRIM)
	plate(placard,Vector3.ZERO,Vector3(1.37,1.18,.045),INK)
	Press.face(placard,Vector3(0,.433,.027),Vector2(1.297,.271),Car.PLATES,Rect2i(630,2,622,206),Basis.IDENTITY,.32)
	for i in rules.size():
		Press.face(placard,Vector3(0,.083-i*.423,.027),Vector2(1.297,.403),Car.PLATES,RULE_MARKS[rules[i]],Basis.IDENTITY,.32)
	light(placard,Vector3(0,.416,.423),Color("ffe5c2"),.32,1.91)

func update_sign(s: Dictionary):
	var called=Car.called(s)
	var ready=chapter.game.objectives_done() if s.get("power_done",false) else false
	var next=("可呼叫" if s.get("case_delivered",false) else "请交档") if ready else "待交接" if s.get("power_done",false) else "门禁失效" if not visitor.is_empty() else "电梯断电"
	var doors=called and s.elapsed>=s.elevator_ready_at
	if called: next="已到站" if doors else "到站  %02d 秒"%Car.eta(s)
	if Fault.quiet(s):
		next="联锁跳脱" if visitor.is_empty() else "乘员超数"
	if status==next: return
	status=next; working=ready or called
	var color=GOLD if called and not doors else Clearance.VFD if working else GOLD if s.get("power_done",false) else STOP
	sign.text=next; sign.modulate=color
	signal_car("07    /    下行站台" if doors else "接驳梯    %02d 秒"%Car.eta(s) if called else "07    /    交档" if working else "B1    /    来访核验",color)
	tag.text="S-"+str(chapter.public.code) if Fault.quiet(s) or not visitor.is_empty() else "走入轿厢" if doors else "来梯上行" if called else "出楼档案" if working else "交接工单" if s.get("power_done",false) else "备用配电   /   B"
	beam.light_color=color

func clear_threshold(p):
	# Old saves may touch the former back wall, including the space
	# now occupied by the reader and its return. Never move a valid
	# passenger out of the car on a reconnect.
	var s=chapter.game.state
	var at=to_local(p.global_position)
	if absf(at.y)>=1. or at.z<=-3.43 or at.z>=.46 or absf(at.x)>=3.21: return
	var unloading=s.has("intake_arrival") and not s.intake_arrival.has("trip_at")
	var boarding=Car.called(s) and s.elapsed>=s.elevator_ready_at and not s.has("lift_full_at")
	if (unloading or boarding) and (absf(at.x)<1.1 or at.z<-.90 and absf(at.x)<1.33): return
	at.z=.48
	p.global_position=to_global(at)

func dress_echo():
	# Use the car's floor and light well. Mask the platform number until
	# a real call; the old cover only left 6 cm behind the actor's hips.
	backing.position.z=-2.83
	cabin.car_lights.emission_energy_multiplier=.19
	cabin.car_lights.albedo_color=Color("868c97")
	var b=preload("res://scripts/campaign/residential_mesh.gd").new()
	for i in 20:
		b.box(Vector3(0,.053+i*.131,-1.904),Vector3(3.01,.124,.018),Color("242c3a"),b.METAL)
		b.box(Vector3(0,.011+i*.131,-1.89),Vector3(3.01,.009,.013),Color("515868"),b.METAL)
	for x in [-1.28,-.56,.56,1.28]:
		b.box(Vector3(x,1.304,-1.882),Vector3(.048,2.62,.033),CAST,b.METAL)
	b.mount(pocket,"ServiceShutter",1,12.)
	var felt=preload("res://scripts/campaign/contact_felt.gd").new()
	felt.patch(Vector3(0,.001,.01),.52,.33,.51)
	for x in [-.13,.13]: felt.patch(Vector3(x,.001,.03),.123,.246,.84)
	felt.lay(pocket,"Footing",1)
	inside.light_specular=.11
	rear=light(pocket,Vector3(-.39,1.99,-.7),Color("ff8255"),.73,2.68)
	rear.light_specular=.19
	if chapter.public.evidence.has("morning_bowl"):
		var china=visitor.item.get_child(0)
		china.material_override=china.get_active_material(0).duplicate()
		china.material_override.roughness=.69
		china.material_override.albedo_color=Color("c3bfae")
		var sounds=chapter.game.sound.samples
		if not sounds.has("supper_answer"):
			sounds.supper_answer=preload("res://scripts/campaign/opposite_setting.gd").clink(863.)

func reveal(t: float):
	if visitor.is_empty():
		var face=preload("res://scripts/campaign/safe07_fittings.gd").new()
		pocket.add_child(face)
		visitor=Tape.impostor(chapter,face,pocket,chapter.public.evidence.has("morning_bowl"))
		visitor.body.scale=Vector3.ONE*.96
		visitor.body.animation.play("motion/carry_idle")
		visitor.body.animation.pause()
		dress_echo()
		pocket.show(); inside.show()
	var lift=smoothstep(.22,1.04,t)
	var turn=smoothstep(.85,1.55,t)
	var gap=.418*(1.-smoothstep(PULL_SHUT,JAM,t))
	leaves[0].position.x=-.69-gap; leaves[1].position.x=.69+gap
	visitor.body.rotation.y=.07
	visitor.body.animation.seek(t,true)
	Tape.present_item(visitor.body,visitor.hands,visitor.item,chapter.public.evidence.has("morning_bowl"),lift,turn)
	# Follow the person who saw the duplicate, not the lobby camera.
	# Never swivel the hips with the neck or slide planted shoes sideways.
	if is_instance_valid(visitor.hands):
		var p=chapter.game.local_player
		var gaze=pocket.to_local(p.position+Vector3.UP*(1.13 if p.crouching else 1.57))-Vector3(0,1.55,0)
		var yaw=clampf(atan2(gaze.x,maxf(.3,gaze.z))-.07,-.56,.56)
		var pitch=-atan2(gaze.y,maxf(.7,Vector2(gaze.x,gaze.z).length()))
		visitor.hands.head_pitch=lerpf(.29,clampf(pitch,-.22,.28),turn)
		visitor.hands.head_yaw=lerpf(.28,yaw,turn)
		visitor.hands.lean=.046*turn
	# The canteen's answering clink comes from inside the car this time.
	# Starting a save after the beat must not play it late.
	if echo_time>=0. and echo_time<1.13 and t>=1.13:
		var left=chapter.public.evidence.has("morning_bowl")
		chapter.game.sound.spatial("supper_answer" if left else "desk_paper",visitor.item.global_position,-9. if left else -11.)
	var gone=smoothstep(1.54,2.09,t)
	inside.light_energy=(.36+.12*turn)*(1.-gone)
	rear.light_energy=.82*(1.-smoothstep(1.11,1.16,t))+.14*(1.-gone)
	cabin.car_lights.emission_energy_multiplier=.22*(1.-gone)

# In the facility the local body normally stays hidden. Only lend it to
# the same mirror layer used upstairs while the glass is in view.
func update_mirror(live: bool,ghost: bool=false,intensity: float=1.):
	var glass=cabin.mirror
	var p=chapter.game.local_player
	var observer=live and is_instance_valid(p) and not p.hidden and not p.captured
	if observer and glass.reflect_car(chapter,chapter.game.state.elapsed,ghost,intensity):
		if not p.avatar.visible and not (p.camera.cull_mask & glass.BODY):
			mirror_body=p.avatar
			chapter.mesh_layers(mirror_body,glass.BODY)
			mirror_body.show()
	elif is_instance_valid(mirror_body):
		mirror_body.hide()
		chapter.mesh_layers(mirror_body,glass.WORLD)
		mirror_body=null

func sync_car(s):
	var owner=chapter.game.players.get(s.get("case_carrier",0))
	var feed=0.
	if is_instance_valid(owner) and owner.hold_key=="exit": feed=clampf(owner.hold_progress/Car.FILE_TIME,0.,1.)
	if s.get("case_delivered",false): feed=1.
	intake.update(self,s,owner,feed)
	for i in slot.size():
		var color=Clearance.VFD if (i+1)<=feed*6. else GOLD if working else INK
		slot[i].emission=color; slot[i].albedo_color=color
	cabin.motor(chapter.game,stop,backing,leaves)
	if Car.called(s) or is_instance_valid(mirror_body):
		update_mirror(Car.called(s) and not backing.visible,false,cabin.glow.light_energy)

# Stop on 07 with everyone still in the car. The light curtain remains
# live until the last body is beyond both the sill and the closing slab.
const UNSEAL=.77
const LATCH=Car.CLOSE+.92
const REOPEN=.29

func arrival_tick(s: Dictionary):
	if not s.has("intake_arrival") or s.intake_arrival.has("trip_at"): return
	if s.elapsed<UNSEAL+Car.OPEN: return
	var entry=s.intake_arrival
	for p in chapter.game.players.values():
		if p.captured or p.death_until>s.elapsed: continue
		if absf(p.position.x)<2.21 and p.position.z>=Car.LANDING.z-.78:
			entry.erase("clear_at")
			return
	if not entry.has("clear_at"): entry["clear_at"]=s.elapsed
	elif s.elapsed>=entry.clear_at+.58:
		entry["trip_at"]=s.elapsed+LATCH+JAM
		entry.erase("clear_at")

func discharge(s: Dictionary,clock: float) -> bool:
	if not serving_arrival and clock>=0.: return false
	var entry=s.intake_arrival
	var closing=s.elapsed-(float(entry.get("trip_at",INF))-LATCH-JAM)
	var sound=chapter.game.sound
	if elapsed>=0.:
		if elapsed<.35 and s.elapsed>=.35: sound.spatial("lift_chime",Car.THRESHOLD,-11.)
		Car.travel_sound(sound,elapsed,s.elapsed,UNSEAL,0.)
		if entry.has("trip_at"):
			var start=entry.trip_at-JAM-LATCH
			Car.travel_sound(sound,elapsed,s.elapsed,start,Car.CLOSE)
			if elapsed<start+1.27 and s.elapsed>=start+1.27:
				sound.spatial("door_pound",Car.THRESHOLD,-8.)
	if clock>=0.:
		serving_arrival=false
		update_mirror(false)
		motor(0.,false)
		backing.show()
		Press.change(cabin.destination,"service03",Press.office(Car.PLATFORM),.29)
		cabin.channel.text=""; cabin.count_text.text=""
		cabin.marker.show(); cabin.glow.light_energy=0.
		for led in cabin.marker.get_children(): led.hide()
		cabin.car_lights.emission_energy_multiplier=0.
		cabin.car_lights.albedo_color=INK
		indicator.text="07"; indicator.modulate=STOP
		status=""
		return false
	if not serving_arrival:
		serving_arrival=true
		Press.change(cabin.destination,"service03",Press.office(Car.FACILITY),.29)
	var gap=smoothstep(UNSEAL,UNSEAL+Car.OPEN,s.elapsed)*(1.-smoothstep(0.,Car.CLOSE,closing))
	gap+=smoothstep(-REOPEN,0.,clock)*.418/1.403
	motor(gap,s.elapsed>=UNSEAL+Car.OPEN and closing<0.)
	backing.visible=closing>=Car.CLOSE
	var energy=(.09+.91*smoothstep(.16,.59,s.elapsed))*(1.-smoothstep(.5,.93,closing))
	var extra=s.elapsed<.65 or closing>1.26
	var count=int(entry.count)
	var repeated="S-"+str(chapter.public.code)
	var direction="B1   到 站" if s.elapsed<UNSEAL else "请 出 梯" if closing<0. else "07"
	inbound(repeated if extra else direction,count,count,extra,energy,7.,"B1   /   核验层")
	update_mirror(closing<Car.CLOSE,extra,energy)
	signal_car("B1    /    核 验 层",Clearance.VFD if not extra else GOLD)
	sign.text="乘员超数" if extra else "到 站"
	sign.modulate=STOP if extra else Clearance.VFD
	tag.text=repeated
	beam.light_color=Clearance.VFD; beam.light_energy=.34
	# The guidance strip initially conducts the passengers towards the
	# gate. When a hand hits the shut door, it runs the other way.
	var flow=Track.DARK
	if closing>=1.27: flow=Track.RETURN
	elif closing<Car.CLOSE and s.elapsed>=UNSEAL+.19: flow=Track.OFFLOAD
	run_strip(flow,s.elapsed)
	return true

func _process(_delta):
	var game=chapter.game; var s=game.state
	if game.phase!="playing" or game.subway.active() or not s.get("campaign_mode",false) or not is_instance_valid(game.local_player):
		if is_instance_valid(mirror_body): update_mirror(false)
		intake.standby()
		return
	if not is_instance_valid(placard): post_rules(s.rules)
	var t=float(s.elapsed)
	if t==elapsed:
		if intake.live and not game.field_devices.available():
			intake.standby()
			sign.show(); tag.show()
		return
	if elapsed>t and visitor.is_empty(): elapsed=t
	var arrival=s.get("intake_arrival",{})
	var age=t-float(arrival.get("trip_at",t+100.))
	fault.follow(s,age)
	var beat=age+JAM if not arrival.is_empty() else t
	if not arrival.is_empty() and discharge(s,beat):
		elapsed=t
		echo_time=beat
		return
	var fresh=chapter.public.get("evidence",{}).has("morning_return") and beat<JAM and is_instance_valid(pocket)
	if fresh and echo_time<0 and beat<.4: game.sound.spatial("switch",global_position,-11)
	if fresh:
		if echo_time>=0.: Car.travel_sound(game.sound,echo_time,beat,PULL_SHUT,JAM-PULL_SHUT)
		reveal(beat)
	elif not visitor.is_empty():
		leaves[0].position.x=-.69; leaves[1].position.x=.69
		visitor.clear(); pocket.hide(); pocket.queue_free(); inside.hide()
		backing.position.z=-.39
		cabin.car_lights.emission_energy_multiplier=0.
		cabin.car_lights.albedo_color=INK
	echo_time=beat
	if elapsed>=0.: Car.called_sound(game.sound,s,elapsed)
	update_sign(s)
	sync_car(s)
	beam.light_energy=.37 if working else .46+1.68*maxf(0.,1.-absf(beat-JAM)*3.)+.11*sin(t*4.2)
	var flow=Track.DARK
	if s.get("elevator_called",false) and s.elapsed>=s.elevator_ready_at-Car.OPEN:
		flow=Track.BOARD
	elif fresh and not arrival.is_empty():
		flow=Track.RETURN
	elif beat>=JAM and not Fault.quiet(s) and not s.get("power_done",false):
		flow=Track.HALL
	run_strip(flow,t)
	elapsed=t

func run_strip(flow: Track,t: float):
	var reverse=flow in [Track.RETURN,Track.BOARD]
	if last_track!=flow:
		last_track=flow
		var tint=STOP if flow==Track.RETURN else GOLD if flow==Track.HALL else Clearance.VFD
		for i in path_legs.size():
			var bar=path_legs[i]
			bar.visible=flow!=Track.DARK
			bar.rotation.y=PI*.5 if reverse else -PI*.5
			seams[i].emission=tint
			seams[i].albedo_color=tint
	if flow==Track.DARK: return
	var travel=int(t*(7. if reverse else 5.))
	for i in seams.size():
		var hot=posmod(travel+i,6)<2 if reverse else posmod(travel,9)==i
		var power=(2.2 if reverse else 1.65) if hot else (.36 if reverse else .19)
		seams[i].emission_energy_multiplier=power
