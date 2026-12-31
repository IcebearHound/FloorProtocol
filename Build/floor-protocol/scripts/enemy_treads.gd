extends RefCounted
## Every peer hears its own side of the door. The server already supplies
## positions, actor generations and attack states. Never run an audio RPC.
const Levels=preload("res://scripts/campaign/safe07_levels.gd")
const Uniform=preload("res://scripts/campaign/night_uniform.gd")
const Shoe=preload("res://scripts/shoe_contact.gd")
const Listener=preload("res://scripts/player_hearing.gd")
# The mixing desk lists cues before any actor exists. staff_avatar loads
# the motion bank on the ordered field reader before the first footfall.
static var Motion: Script:
	get:
		if Motion==null: Motion=load("res://scripts/actor_motion.gd")
		return Motion
const SCREEN=&"Beyond door"
const LEVEL={"brute":-15.,"listener":-20.,"watcher":-17.,"stalker":-18.,
	"gaze":-17.,"alley":-14.,"courier":-17.,"visitor":-18.}
const TRIM=[.978,1.006,.989,1.034,1.013,.974,1.02,.997,1.011,.983,1.027]
var patrol={}
var pairs={}

static func paths() -> Dictionary:
	var out={}
	for role in LEVEL:
		for i in 4:
			var file=role+"_"+str(i)
			out["step_hunt_"+file]="res://assets/audio/footfalls/"+file+".wav"
	return out

static func prepare_bus():
	if AudioServer.get_bus_index(SCREEN)>=0: return
	AudioServer.add_bus()
	var index=AudioServer.bus_count-1
	AudioServer.set_bus_name(index,SCREEN)
	AudioServer.set_bus_send(index,&"SFX")
	var panel=AudioEffectLowPassFilter.new()
	panel.cutoff_hz=1280.
	panel.resonance=.21
	panel.db=AudioEffectFilter.FILTER_12DB
	AudioServer.add_bus_effect(index,panel)

# Public motion drives the distance budget even when a camera is asleep.
# Visible staff rigs plant the left foot at 1/4 and the right foot at 3/4.
# Contact numbers advance off camera too; no delayed burst on approach.
class Travel:
	var previous=Vector3.INF
	var last=-1.
	var progress=.5
	var phase=INF
	var count=0
	var side=1

	func advance(at: Vector3,now: float,span: float,foot:=INF) -> bool:
		var delta=at-previous
		var reset=last<0. or now<last or now-last>.45 or span<=0. or delta.length_squared()>2.25
		if reset:
			progress=.5; previous=at; last=now; phase=foot
			return false
		var walk=Vector2(delta.x,delta.z).length()
		if walk<.001 or now==last: return false
		previous=at; last=now
		progress+=walk/span
		var before=phase
		phase=foot
		var visible=is_finite(before) and is_finite(foot) and fposmod(foot-before,2.)<1.
		if visible and floori(before)!=floori(foot):
			if progress<.34: return false # A cross-fade just after a planted foot.
			side=floori(foot)
			progress=0.
		else:
			# A missed animation update cannot silence a whole corridor.
			if progress<(1.36 if visible else 1.): return false
			side=1-side
			progress=fmod(progress,1.)
		count+=1
		return true

static func phase_of(actor) -> float:
	if not is_instance_valid(actor) or actor.get("animation_sleeping"): return INF
	var clip=actor.get("animation")
	if not is_instance_valid(clip) or not clip.is_playing(): return INF
	if String(clip.current_animation).trim_prefix("motion/") not in Motion.GAITS or clip.current_animation_length<=0.: return INF
	return fposmod(2.*clip.current_animation_position/clip.current_animation_length-.5,2.)

static func span(mode: String) -> float:
	if mode=="charge": return .94
	if mode=="inspect": return .46
	if mode not in ["walk","run"]: return 0.
	# One sound per support change in the captured two-step cycle.
	return Motion.Style.stride(mode)*.5

static func floor_at(layout,at: Vector3) -> String:
	if Levels.in_freight(at): return "metal"
	if not Levels.flight(at).is_empty(): return "vault"
	match layout.at(at).get("floor",""):
		"grating": return "metal"
		"wood": return "board"
		"tile": return "tile"
		"damp": return "water"
	return "vault"

# The two mono transients share ONE positional slot, one hearing-ring pulse
# and one priority. All source samples have already been warmed at startup.
func pair(samples: Dictionary,key: String,flooring: String,take: int) -> AudioStream:
	if flooring=="": return samples[key]
	var bed="step_metal" if flooring=="metal" else "step_"+flooring+"_"+str(take)
	var id=key+":"+bed
	if not pairs.has(id):
		var both=AudioStreamSynchronized.new()
		both.stream_count=2
		both.set_sync_stream(0,samples[key])
		both.set_sync_stream(1,samples[bed])
		both.set_sync_stream_volume(1,-5. if flooring in ["metal","water","board"] else -8.)
		pairs[id]=both
	return pairs[id]

func land(fx,role: String,mode: String,at: Vector3,side: int,count: int,body=null):
	var g=fx.game
	var ear=g.local_player
	if fx.samples.is_empty() or g.phase!="playing" or not is_instance_valid(ear): return
	var origin=Listener.spatial_origin(ear)
	if origin.distance_squared_to(at)>22.*22.: return
	var loading=g.get("campaign_loading")
	if loading and loading.busy: return
	if role=="borrower":
		# A stolen face still wears the crew's shoes. The reveal owns its tell.
		fx.spatial("step",at,-23.)
		return
	var take=side+2*(((count-1)>>1)&1)
	var key="step_hunt_"+role+"_"+str(take)
	if not fx.samples.has(key): return
	var floor_kind=Shoe.surface(body,g.campaign) if body!=null else floor_at(g.world.layout,at)
	var mix=pair(fx.samples,key,floor_kind,take)
	var db=float(LEVEL[role])
	var pitch=TRIM[count%TRIM.size()]
	match mode:
		"charge": db+=3.; pitch*=.93
		"run": db+=1.6; pitch*=1.043
		"inspect": db-=2.; pitch*=.967
	# Sample the door only on contact. Do not drag a planted sound along
	# with its owner, or low-pass a later warning that borrows the slot.
	var blocked=not g.clear_line(origin,at+Vector3.UP*.68)
	fx.play_point(key,at,db-(6. if blocked else 0.),mix,pitch,null,blocked)

func porter(fx,actor,m: Dictionary):
	var side=0 if actor.phase<.5 else 1
	land(fx,m.kind,m.mode,actor.limbs[side].boot.global_position,side,actor.landings)

func facility(fx):
	var g=fx.game
	var s=g.state
	if s.is_empty():
		patrol.clear()
		return
	var now=float(s.elapsed)
	var live=[]
	if s.has("rules") and preload("res://scripts/night_bell.gd").active(s):
		patrol.clear()
		return
	for m in s.get("monsters",[]):
		# Uniforms plant actual articulated boots in NightPorter.pose().
		if s.get("campaign_mode",false) and Uniform.DYES.has(m.kind): continue
		var id=int(m.serial)
		live.append(id)
		if not patrol.has(id): patrol[id]=Travel.new()
		var track=patrol[id]
		var view=g.monsters.views.get(str(m.home))
		var stride=span(m.mode)
		if stride>0. and m.kind=="borrower": stride=.64
		var phase=INF if stride==0. or m.kind=="borrower" else phase_of(view)
		if track.advance(m.pos,now,stride,phase):
			var foot=Vector3(cos(m.yaw),0.,-sin(m.yaw))*(.105 if track.side else -.105)
			land(fx,m.kind,m.mode,m.pos+foot+Vector3.UP*.065,track.side,track.count)
	# The cloaked guest is invisible but audible. A real stare stops it.
	if s.get("mimic_active",false) and not s.get("mimic_watched",false) and now>=s.get("recoil_until",0.) and s.get("grip",{}).is_empty():
		var id="gaze:"+str(s.get("mimic_started",0.))
		live.append(id)
		if not patrol.has(id): patrol[id]=Travel.new()
		var track=patrol[id]
		if track.advance(s.mimic,now,.97):
			land(fx,"gaze","run",s.mimic+Vector3.UP*.05,track.side,track.count)
	for id in patrol.keys():
		if id not in live: patrol.erase(id)

func resident(c,body,key: String,row: Dictionary,rush: bool,tracks: Dictionary):
	if (not body.moving or not body.is_visible_in_tree() or c.paused or c.failure
			or row.get("hopping",false) or row.has("tell") or row.get("listening",false)):
		tracks.erase(key)
		return
	var fleeing=key.begins_with("camp_flee_")
	var hostile=rush or row.chasing
	if not tracks.has(key): tracks[key]=Travel.new()
	var track=tracks[key]
	var mode="run" if rush or fleeing or body.avatar.locomotion=="run" else "walk"
	# Use the replicated position for distance. A client easing its mesh to
	# a new snapshot must not walk through a teleport or after a stop.
	var feet=Vector3(row.position[0],row.position[1],row.position[2])
	var step=body.avatar.run_metres*.5 if fleeing and body.avatar.run_metres>0. else span(mode)
	if not track.advance(feet,c.public.total_time,step,phase_of(body.avatar)): return
	var at=body.to_global(Vector3(.094 if track.side else -.094,.06,.068))
	if not hostile:
		c.game.sound.spatial("step",at,-19. if fleeing else -31.)
		return
	var role="alley" if rush else "courier" if key in ["fake_courier","optional_courier"] else "visitor"
	land(c.game.sound,role,mode,at,track.side,track.count,body)
