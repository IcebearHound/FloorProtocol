extends RefCounted
## Local feedback only. Sample once per physics step, including the handoff
## between free movement and the hatch struggle. No queued or infinite buzz.
## Each cue is (high-frequency motor, low-frequency motor, seconds).
const HURT=Vector3(.27,.56,.135)
const GRAB=Vector3(.46,.63,.18)
const CATCH=Vector3(.27,.035,.047)
const FREE=Vector3(.37,.13,.086)
const DEFLECT=Vector3(.49,.11,.072)
const DODGE=Vector3(.22,.04,.06)
const LAND=Vector3(.045,.19,.066)
const BUMP=Vector3(.29,.35,.092)
const SHIFT=Vector3(.048,.145,.041)
const SLIP=Vector3(.22,.063,.078)
const SOCKET=Vector3(.255,.046,.041)
const SLAP=Vector3(.39,.085,.052)
const CAST=Vector3(.15,.055,.042)
const PHONE=Vector3(.32,.19,.22)

var _device=-1
var _sent=Vector3.ZERO
var _previous={}
var _quiet=0.
var _danger=0.

# An input event's device number is not proof of a physical motor. In
# particular, our UI and route tests also emit ordinary joypad events.
func _hardware(game,id: int) -> bool:
	if DisplayServer.get_name()=="headless" or not Input.has_joy_vibration(id): return false
	if id==_device: return true # A disconnect clears Godot's motor capability.
	if OS.has_environment("FLOOR_PROTOCOL_QA_DIR") or not game.pointer._desktop_capture_allowed(): return false
	if not game.startup_preparation_allowed() or id not in Input.get_connected_joypads() or not Input.is_joy_known(id): return false
	var info=Input.get_joy_info(id)
	return not info.has("steam_input_index") and (info.has("xinput_index") or (int(info.get("vendor_id",0))>0 and int(info.get("product_id",0))>0))

func _matches() -> bool:
	return _sent!=Vector3.ZERO and Input.get_joy_vibration_strength(_device)==Vector2(_sent.x,_sent.y) and is_equal_approx(Input.get_joy_vibration_duration(_device),_sent.z)

func _play(pulse: Vector3) -> bool:
	if Input.is_joy_vibrating(_device) and not _matches(): return false
	Input.start_joy_vibration(_device,pulse.x,pulse.y,pulse.z)
	return true

func _cancel():
	# Godot retains the last command after the duration expires. Do not
	# silence a later effect that has taken over this controller's slot.
	if _matches(): Input.stop_joy_vibration(_device)

func stop():
	if _sent!=Vector3.ZERO: _cancel()
	_device=-1; _sent=Vector3.ZERO
	_previous={}; _quiet=0.; _danger=0.

func _sample(game,p,c) -> Dictionary:
	var f=c.public.get("five_day",{})
	var pin={}
	if c.active and f.get("event","")=="D5-06" and int(f.get("injury",{}).get("actor",0))==p.peer_id:
		pin=f.world.get("hatch_struggle",{})
	var seat=c.rides.riders.get(p.peer_id,{}) if c.active else {}
	var ride=seat.get("v")
	var wheel=ride!=null and ride.car and seat.get("seat",-1)==0
	var walking=c.active and not (p.traversing or p.lift_riding or p.hidden or p.captured or p.downed)
	return {
		"actor":p.get_instance_id(),"epoch":c.session_clock_epoch,"active":c.active,
		"revision":p.position_revision,"trail":p.trail_revision,"at":p.global_position,
		"time":float(c.public.get("total_time",0.) if c.active else game.state.get("elapsed",0.)),
		"impact":p.get_meta("community_impact",-1),"deflect":p.get_meta("deflected_until",-1.),
		"dodge":p.sidestep.until,"grabbed":pin.get("grabbed",false),"released":pin.get("released",false),
		"step":int(pin.get("escape",{}).get("phase",0)),
		"contacts":p.soles.contacts,"ground":walking and p.grounded,
		"slap":int(p.get_meta(&"slap_contact",0)),
		"cast":int(p.get_meta(&"cast_release_ms",0)),
		"phone":int(p.get_meta(&"phone_ring_ms",0)),
		"detent":int(p.get_meta(&"frame_detent",0)) if walking and f.get("event","")=="D3-05" else -1,
		"fall":-p.velocity.y if walking and not p.grounded else 0.,
		"vehicle":ride.get_instance_id() if ride else 0,"trip":ride.generation if ride else 0,
		"bump":ride.bump if ride else 0.,"speed":absf(ride.motion.speed) if ride else 0.,
		"gear":ride.motion.gear if wheel else 0,"slip":ride.motion.skid if wheel else 0.
	}

func _continuous(a: Dictionary,b: Dictionary) -> bool:
	if a.is_empty() or a.actor!=b.actor or a.epoch!=b.epoch or a.active!=b.active: return false
	if a.revision!=b.revision or a.trail!=b.trail or a.at.distance_squared_to(b.at)>2.25: return false
	return b.time>=a.time and b.time-a.time<1.

func _cue(a: Dictionary,b: Dictionary) -> Vector3:
	# The pin also deals damage. A single grip supersedes the contact hit;
	# an interrupted or failed attempt never feels like pulling free.
	if b.grabbed and not a.grabbed: return GRAB
	if b.impact>a.impact and not b.grabbed: return HURT
	if a.grabbed and b.released and not b.grabbed: return FREE
	if a.grabbed and b.grabbed and b.step==a.step+1 and b.step in [1,2]: return CATCH
	if b.deflect>a.deflect and b.deflect>b.time: return DEFLECT
	if b.dodge>a.dodge and b.dodge>b.time: return DODGE
	# A real chassis rejection, not a handbrake or a speed correction.
	if b.vehicle and b.vehicle==a.vehicle and b.trip==a.trip and a.bump<=0. and b.bump>0. and a.speed>3.: return BUMP
	# Require both a fast descent and the shoe's actual surface receipt.
	if a.fall>4.8 and b.ground and b.contacts>a.contacts: return LAND
	if a.detent>=0 and b.detent==a.detent+1: return SOCKET
	# A local palm contact, never the wind-up, a miss or a bystander's cue.
	if b.slap>a.slap: return SLAP
	if b.cast>a.cast: return CAST
	if b.phone>a.phone: return PHONE
	# Handoff and reconnect are snapshots, never simulated shifts. Only the
	# driver feels the driveline; a passenger still feels an actual impact.
	if a.gear and b.gear and b.vehicle==a.vehicle and b.trip==a.trip:
		if a.slip<.48 and b.slip>=.48 and b.speed>4.: return SLIP
		if b.gear==a.gear+1 and b.speed>a.speed: return SHIFT
	return Vector3.ZERO

func tick(game,device: int,intensity: float,dt: float):
	if device<0 or not is_finite(intensity) or intensity<=0. or intensity>1. or not is_finite(dt) or dt<=0. or dt>.2:
		stop(); return
	if not is_instance_valid(game) or not _hardware(game,device):
		stop(); return
	var p=game.local_player; var c=game.campaign; var pad=game.field_pad
	if game.qa_mode or game.quitting or game.phase!="playing" or game.ui_block or not game.pointer.focused:
		stop(); return
	if not is_instance_valid(pad) or pad.pad!=device or pad.receiver.opened or pad.mode not in ["field","pin"]:
		stop(); return
	if not is_instance_valid(p) or not p.local or p.dev_flying or not is_instance_valid(c) or c.paused or c.failure:
		stop(); return
	var current=_sample(game,p,c)
	if device!=_device or not _continuous(_previous,current):
		stop(); _device=device; _previous=current
		return
	var cue=_cue(_previous,current)
	_previous=current
	_quiet=maxf(0.,_quiet-dt); _danger=maxf(0.,_danger-dt)
	if cue==Vector3.ZERO: return
	var urgent=cue==HURT or cue==GRAB
	if _danger>0. or (_quiet>0. and not urgent): return
	var pulse=Vector3(cue.x*intensity,cue.y*intensity,cue.z)
	if not _play(pulse): return
	_sent=pulse
	_quiet=.15 if cue in [SOCKET,SHIFT] else .32 if cue==SLIP else .58
	if urgent: _danger=.46
