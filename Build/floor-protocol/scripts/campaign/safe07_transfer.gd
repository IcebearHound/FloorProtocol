extends "res://scripts/campaign/safe07_landing.gd"
## Inbound trip. Calling at the intercom, clearing the sill, and leaving the
## floor are three different events. Only the host can commit the latter.
const Hall=preload("res://scripts/campaign/safe07_concourse.gd")
const RECALL=1.38
const RUN=5.54
const CAB_OFFSET=Vector3(0,1.1,-1.77)
const MOTOR_RATE=12000
static var traction: AudioStreamWAV
var panel: Vfd
var counter: Digits
var prior=-1.
var prior_close=-100.
var engine: AudioStreamPlayer3D
var well: OmniLight3D
var mirror=preload("res://scripts/campaign/safe07_silver.gd").new()

func install(c):
	name="TransferLift"
	position=Hall.LIFT
	build_frame(c.game.world,true)
	cabin.build_car(true)
	cabin.add_child(mirror); mirror.build()
	Clearance.fit(cabin,Vector3(1.165,1.687,-3.175),.446)
	Clearance.fit(self,Vector3(-1.612,1.915,.172),.331)
	motor(0.,false)
	backing.hide()
	# A destination for route finding, never an E button through the doors.
	var goal=mount(self,CAB_OFFSET)
	goal.name="CarFloor"; goal.set_meta("title","七号梯")
	c.targets["transfer_lift"]=goal
	var reed=mount(self,Vector3(2.347,1.423,.198))
	plate(reed,Vector3.ZERO,Vector3(.862,1.322,.114),INK)
	Press.face(reed,Vector3(0,0,.061),Vector2(.839,1.099),Car.PANELS,Rect2i(2,2,623,676),Basis.IDENTITY,.28)
	panel=Vfd.fit(reed,Vector3(0,.026,.067),Vector2(.592,.151),"待 机",GOLD)
	counter=Digits.put(reed,Vector3(0,-.18,.067),"─ ─",.084,PAPER)
	var board=mount(self,Vector3(-2.364,1.528,.202))
	plate(board,Vector3.ZERO,Vector3(.923,1.243,.117),INK)
	Press.face(board,Vector3(0,0,.063),Vector2(.895,1.146),Car.PANELS,Rect2i(630,2,622,676),Basis.IDENTITY,.24)
	signal_car("07    /    内 部 转 运",GOLD)
	indicator.text="G    /    交 接 厅"
	well=light(self,Vector3(.043,2.397,.762),GOLD,.45,3.94)
	engine=AudioStreamPlayer3D.new()
	engine.name="WindingDrum"; engine.bus="SFX"; engine.volume_db=-6.
	engine.unit_size=3.; engine.max_distance=15.
	if not traction: traction=traction_sound()
	engine.stream=traction
	add_child(engine); engine.position=Vector3(0,2.4,-1.77)

# Braked motor plus rail joints. Noise and shaft speed are local and do
# not consume the shared gameplay RNG. Stop immediately on a cancelled run.
static func traction_sound() -> AudioStreamWAV:
	var wav=AudioStreamWAV.new()
	wav.format=AudioStreamWAV.FORMAT_16_BITS; wav.mix_rate=MOTOR_RATE
	var pcm=PackedByteArray()
	var samples=roundi(RUN*MOTOR_RATE)
	pcm.resize(samples*2)
	var rng=RandomNumberGenerator.new(); rng.seed=7319
	var phase=0.; var roll=0.; var grit=0.
	for i in samples:
		var t=float(i)/MOTOR_RATE
		var drive=smoothstep(.05,.93,t)*(1.-smoothstep(4.34,5.31,t))
		var noise=rng.randf_range(-1.,1.)
		roll=lerpf(roll,noise,.086)
		grit=lerpf(grit,noise,.41)
		phase+=TAU*(29.+40.*drive+1.7*roll)/MOTOR_RATE
		var hum=sin(phase)+.28*sin(phase*2.03)+.09*sin(phase*8.16)
		var joint=exp(-fposmod(t+.047,.678)*39.)
		var arrest=exp(-absf(t-4.905)*13.)
		var body=drive*(.18*hum+.68*roll+grit*(.053+joint*.63))
		body+=arrest*(.42*sin(phase*.724)+grit*.55)
		pcm.encode_s16(2*i,roundi(29500.*clampf(body,-1.,1.)))
	wav.data=pcm
	return wav

static func restore_point(at: Vector3,called: bool) -> Vector3:
	var local=at-Hall.LIFT
	if absf(local.x)<2.966 and local.z>=-3.334 and local.z<.53:
		return at if called and aboard(local,false) else Hall.LOBBY
	return Hall.safe_return(at)

static func aboard(local: Vector3,locked: bool) -> bool:
	return absf(local.x)<1.52 and -local.z>=(.57 if locked else .91) and -local.z<3.23 and local.y>=-.27 and local.y<2.59

func manifest(c,call: Dictionary,now: float) -> bool:
	var locked=now>=float(call.get("full_at",INF))+Car.DWELL
	var inside=0
	for p in c.game.players.values():
		# A saved cabin pose can be restored before the guest has loaded
		# this floor. They count towards the party, not the occupied seats.
		if not p.local and not c.ready_peers.has(p.peer_id): continue
		if p.hidden or p.captured or p.downed or p.health<=0: continue
		if aboard(p.global_position-global_position,locked): inside+=1
	var party=c.game.players.size()
	var changed=call.aboard!=inside or call.party!=party
	call.aboard=inside; call.party=party
	if inside==0 or inside<party or now-call.called_at<RECALL+Car.OPEN:
		if call.erase("full_at"): changed=true
	elif not call.has("full_at"):
		call["full_at"]=now
		changed=true
	elif now>=call.full_at+Car.DWELL+Car.CLOSE+RUN:
		# Publish the last in-car poses before exchanging the world origin.
		# An old save or late join is still outside until physically present.
		c.model.transition("facility")
		c.model.data.revision+=1
		c.public=c.model.public_view()
		c.sync_state()
		c.enter_facility()
		return true
	if changed:
		c.model.data.revision+=1
		c.sync_state()
	return false

func follow(c) -> bool:
	if c.public.stage!="morning" or not c.public.has("safe07_dispatch"): return false
	if c.actions.talking=="alarm": c.actions.finish(true)
	var clock=float(c.public.total_time)
	if c.game.authority and manifest(c,c.model.data.safe07_dispatch,clock): return true
	var call=c.public.safe07_dispatch
	var elapsed=clock-call.called_at
	var close=clock-float(call.get("full_at",INF))-Car.DWELL
	var ride=close-Car.CLOSE
	if elapsed==prior and close==prior_close: return false
	var sound=c.game.sound
	var threshold=to_global(Vector3.UP*1.54)
	if prior<0. and elapsed<.45:
		sound.spatial("radio",c.targets.alarm.global_position,-18.)
		sound.spatial("switch",threshold,-11.)
	# Records loaded after the recall do not replay earlier cues.
	if prior>=0.:
		if prior<.64 and elapsed>=.64: sound.spatial("lift_chime",threshold,-9.)
		if prior<RECALL and elapsed>=RECALL: sound.spatial("lift_drive",threshold,-12.)
		if prior_close< -Car.DWELL and close>=-Car.DWELL: sound.spatial("switch",threshold,-9.)
		if prior_close<0. and close>=0.: sound.spatial("lift_drive",threshold,-11.)
		if prior_close<Car.CLOSE-Car.CONTACT and close>=Car.CLOSE-Car.CONTACT: sound.spatial("lift_seal",threshold,-6.)
		if prior_close<Car.CLOSE and ride>=0.: engine.play()
		if prior_close>=0. and close<0.:
			engine.stop()
			sound.spatial("lift_drive",threshold,-13.)
		if prior_close<Car.CLOSE+3.43 and ride>=3.43: sound.spatial("step_metal",to_global(Vector3(.86,.11,-2.14)),-7.)
		if prior_close<Car.CLOSE+4.91 and ride>=4.91: sound.spatial("switch",threshold,-9.)
	prior=elapsed; prior_close=close
	var opening=elapsed-RECALL
	var gap=smoothstep(0.,Car.OPEN,opening)*(1.-smoothstep(0.,Car.CLOSE,close))
	motor(gap,opening>=Car.OPEN and close<0.)
	var ready=opening>=Car.OPEN
	var color=GOLD if not ready or close>=0. else Clearance.VFD
	well.light_color=color
	well.light_energy=.62+.26*sin(elapsed*4.) if ready and close<0. else .34
	signal_car("07    /    下  行" if close>=0. else "07    /    核验层" if ready else "07    /    调 度",color)
	panel.text="关 门" if close>=0. else "已 放 行" if ready else "收 到"
	panel.modulate=color
	counter.text="%02d / %02d"%[call.aboard,call.party] if ready else "S-"+str(c.public.code)
	var message="正在关门" if close>=0. else "即将下行" if call.has("full_at") else "等候同伴" if call.aboard>0 else "请  进"
	var depth=6.3*smoothstep(.04,5.23,ride)
	if ride>=0.: message="↓   %.1f m"%depth
	# One extra contact appears between floors; the host roster never changes.
	var ghost=ride>=3.43
	var dim=1.-smoothstep(4.83,5.24,ride)*.91
	# The extra relay registers one band. The landing still reads the depth;
	# the public roster and the boarding lock never gain an extra seat.
	inbound("S-"+str(c.public.code) if ghost else message,call.aboard,call.party,ghost,dim,depth,message)
	if ready: mirror.reflect_car(c,clock,ghost,dim)
	return false
