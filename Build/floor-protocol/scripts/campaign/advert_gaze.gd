extends RefCounted
## A private sighting. Only the walking lens turns; body heading, story
## progress and other residents' cameras keep their ordinary owners.
signal ended
const Experience=preload("res://scripts/campaign/five_day_experience.gd")
const Voice=preload("res://scripts/dialogue/qwen_voice.gd")
const REACH=3.
const DWELL=.8
# Enter both shaders on the exposed print, at the first palm strike.
# The remaining shutter travel runs under the recoil, never before the hit.
const CONTACT_CUE=1.17
const SECOND_PALM=.47
const RELEASE=.70
const END=1.05
# Centre and width of the crop on the second print.
const CUTS={
	"GardenSmile":{"crop":Vector3(.456,.504,.52),"sound":"lung_teeth","pitch":1.04},
	"Landing1":{"crop":Vector3(.416,.51,.51),"sound":"strike_silk","pitch":1.08},
	"NorthRoad":{"crop":Vector3(.592,.448,.35),"sound":"strike_hush","pitch":1.2},
	"GardenWest":{"crop":Vector3(.426,.428,.49),"sound":"lung_shutter","pitch":1.14},
	"Promenade":{"crop":Vector3(.469,.319,.35),"sound":"strike_hush","pitch":.86},
	"Orange":{"crop":Vector3(.501,.621,.74),"sound":"lung_teeth","pitch":.86},
	"Parcel":{"crop":Vector3(.54,.333,.51),"sound":"strike_carbon","pitch":1.12},
	"Laundry":{"crop":Vector3(.515,.432,.58),"sound":"strike_guywire","pitch":1.35},
	"Keys":{"crop":Vector3(.641,.257,.43),"sound":"strike_pinhole","pitch":1.05},
	"Umbrella":{"crop":Vector3(.52,.442,.48),"sound":"strike_silk","pitch":.96},
	"Optician":{"crop":Vector3(.266,.444,.43),"sound":"strike_motor","pitch":1.14}
}
const FULL=Vector3(0,0,1)
var sign_key=""
var seen={}
var wait=0.
var watching: MeshInstance3D
var dwell=0.
var last_look=-1
var active=false
var face: MeshInstance3D
var elapsed=0.
var base=Basis.IDENTITY
var framed=Basis.IDENTITY
var plain=0.
var projected=0.

# Remember only the private first sighting, never the timer or camera pose.
# Only the host maps a connection to its durable resident identity.
const MAX_RESIDENTS=128

static func valid(history: Variant) -> bool:
	if not history is Dictionary or history.size()>MAX_RESIDENTS: return false
	for token in history:
		if not token is String or token.length()!=64: return false
		var prints=history[token]
		if not prints is Dictionary or prints.size()>CUTS.size(): return false
		for key in prints:
			if not CUTS.has(key) or not prints[key] is bool or not prints[key]: return false
	return true

static func receipts(c,id: int) -> Dictionary:
	return c.model.data.get("advert_seen",{}).get(c.member_tokens.get(id,""),{})

static func remember(c,id: int,key: String):
	if not c.game.authority or not c.active or c.model.data.get("stage")!="home" or not CUTS.has(key): return
	var token=c.member_tokens.get(id,"")
	if token.length()!=64 or not c.game.players.has(id): return
	var actor=c.game.players[id]
	# A guest may acknowledge only a real board at their validated body.
	# Never trust a supplied position, owner, view direction or off-map id.
	if not actor.local:
		if c.paused or c.failure or actor.downed or actor.hidden or actor.captured or actor.traversing or actor.crouching: return
		if not is_instance_valid(c.map) or not actor.advert.visible(actor,panel_for(c.map,key)): return
	var history=c.model.data.get("advert_seen",{})
	if not history.has(token):
		if history.size()>=MAX_RESIDENTS: return
		history[token]={}
	if history[token].has(key): return
	history[token][key]=true
	c.model.data["advert_seen"]=history
	# No public objective, actor pose or wallet changed. Use the existing
	# serial writer, not a whole-room update on the first frame of a cut.
	c.model.save_hand()

func reset(p,prints: Dictionary):
	if active:
		unwind(p)
		if active: release()
	watching=null; dwell=0.; last_look=-1; wait=0.
	seen=prints.duplicate()

func quiet(p) -> bool:
	if not p.shoulder.allowed(p) or p.shoulder.applied or p.study.held or p.study.phase>0.: return false
	if p.view_running or not p.grounded or p.crouching or p.badge or p.hold_progress>0.: return false
	if p.turn_phase<1. or p.inventory.busy(p) or p.carrying_cargo() or p.game.hud.rules_visible: return false
	var c=p.game.campaign
	if not p.game.authority and (c.receiving_boot or c.arrival_epoch!=c.session_clock_epoch): return false
	if is_instance_valid(c.slap.palm) and c.slap.palm.visible: return false
	var weather=c.five_day.rain.weather
	if not is_instance_valid(weather) or not weather.stable(p) or is_instance_valid(weather.active): return false
	if Voice.active_players>0 or (weather.clock and weather.clock.stop_at>=0): return false
	return c.five_day.exchange.line().is_empty() and Experience.undisturbed(c.public)

static func panel_for(map,key: String) -> MeshInstance3D:
	var district=map.get_node_or_null("DistrictScreens/"+key+"/Enamel")
	return district if district else map.get_node_or_null("StreetAds/"+key+"/Enamel")

func visible(p,panel: MeshInstance3D) -> bool:
	if not is_instance_valid(panel) or not panel.is_visible_in_tree(): return false
	var eye=p.camera.global_position if p.local else p.global_position+Vector3.UP*1.64
	var ray=panel.global_position-eye
	var dist=ray.length()
	var normal=panel.global_basis.z
	# Leave room for the last walking step while the body brakes.
	if dist<.5 or dist>(REACH+.6 if active else REACH): return false
	if -normal.dot(ray)<(.56 if active else .62)*dist: return false
	var art=panel.material_override
	if art.get_shader_parameter("backlight")<=0. and not art.get_shader_parameter("blackout"): return false
	if not active:
		# Bound the camera turn even at arm's length. On narrow posters
		# the centre of the view must still land on the actual print.
		var forward=-p.camera.global_basis.z if p.local else preload("res://scripts/campaign/rain_ground.gd").forward(p)
		if forward.dot(ray)<.96*dist: return false
		var hit=Plane(normal,panel.global_position).intersects_ray(eye,forward)
		if hit==null: return false
		var point=panel.to_local(hit)
		var half_size=panel.mesh.size*.5
		if absf(point.x)>half_size.x or absf(point.y)>half_size.y: return false
		if not p.game.clear_line(eye,hit+normal*.035): return false
	return p.game.clear_line(eye,panel.global_position+normal*.035)

# Poll the street infrequently, but follow a single print every physics
# tick. A scripted pose or pause may skip step() entirely, breaking the look.
func watch(p,dt: float):
	if seen.size()==CUTS.size(): return
	if is_instance_valid(watching):
		var tick=Engine.get_physics_frames()
		if tick==last_look+1 and visible(p,watching) and quiet(p):
			last_look=tick
			dwell+=dt
			if dwell<DWELL: return
			strike(p,watching,str(watching.get_parent().name))
		watching=null
		dwell=0.
		return
	wait-=dt
	if wait>0.: return
	wait=.15
	if not p.shoulder.allowed(p) or not is_instance_valid(p.game.campaign.map): return
	var map=p.game.campaign.map
	for key in CUTS:
		if seen.has(key): continue
		var panel=panel_for(map,key)
		if not visible(p,panel) or not quiet(p): continue
		watching=panel
		dwell=0.
		last_look=Engine.get_physics_frames()
		return

func release():
	if is_instance_valid(face):
		face.material_override.set_shader_parameter("cue",-1.)
		face.material_override.set_shader_parameter("contact_crop",FULL)
	ended.emit()
	active=false
	face=null
	sign_key=""
	wait=18.

func strike(p,panel: MeshInstance3D,key: String):
	active=true
	face=panel
	sign_key=key
	seen[key]=true
	elapsed=0.
	var cut=CUTS[key]
	var sound=p.game.sound
	sound.effect(cut.sound,-13.,cut.pitch,ended)
	sound.effect("lung_chest",-10.5,1.08,ended)
	sound.effect("lung_filament",-16.,.84,ended)
	if p.game.authority: remember(p.game.campaign,p.peer_id,key)
	else: p.game.campaign.request("advert_seen",key)

func contact(p,previous: float) -> float:
	var cue=CONTACT_CUE+elapsed
	if sign_key=="Promenade": cue=maxf(cue,1.41) # expose the last row of bathers
	face.material_override.set_shader_parameter("cue",cue)
	var sound=p.game.sound
	# Pull the beds away, not the dialogue, nearby warnings or SFX bus.
	if elapsed<.46: sound.hold_breath(.78)
	if previous<.26 and elapsed>=.26 and elapsed<.44:
		sound.effect("attack_breath",-16.,.87 if sign_key!="Laundry" else 1.18,ended)
	var crop: Vector3=CUTS[sign_key].crop
	var age=elapsed
	if sign_key=="Landing1" and elapsed>=SECOND_PALM:
		age-=SECOND_PALM
		crop.x=.696
		if previous<SECOND_PALM and age<.11:
			sound.effect("attack_hit",-10.,.81,ended)
	# Hold the peak across several render frames; only the recoil eases.
	var weight=1.-smoothstep(.12,.46,age) if p.game.horror_fx else 0.
	var window=Vector3(crop.x-crop.z*.5,crop.y-crop.z*.5,crop.z)
	face.material_override.set_shader_parameter("contact_crop",FULL.lerp(window,weight))
	return weight if p.game.head_bob else 0.

# Undo only our own projection before a chair, lift or other scripted
# pose can take the next tick. Never write back over a replacement lens.
func unwind(p):
	var eye=p.camera
	if projected==0.:
		release(); return # last tick ended in a scripted pose
	var same_angle=eye.basis.is_equal_approx(framed)
	var same_lens=is_equal_approx(eye.fov,projected)
	if same_angle: eye.basis=base
	if same_lens: eye.fov=plain
	projected=0.
	if not same_angle or not same_lens or not quiet(p): release()

func step(p,dt: float):
	if not p.free_look_presented:
		watching=null
		dwell=0.
		if active: release()
		return
	var previous=0.
	if not active:
		watch(p,dt)
		if not active: return
	else:
		previous=elapsed
		elapsed+=dt
		if elapsed>=END or p.shoulder.applied or not visible(p,face):
			release(); return
	var eye=p.camera
	var ray=face.global_position-eye.global_position
	p.free_look_presented=false
	var weather=p.game.campaign.five_day.rain.weather
	weather.wait=maxf(weather.wait,2.)
	var pressure=contact(p,previous)
	base=eye.basis
	plain=eye.fov
	framed=Basis.looking_at(p.global_basis.inverse()*ray,Vector3.UP)
	if elapsed>RELEASE: framed=framed.slerp(base,smoothstep(RELEASE,END,elapsed))
	var span=eye.get_viewport().get_visible_rect().size
	var height=maxf(face.mesh.size.y,face.mesh.size.x*span.y/span.x)
	var close=rad_to_deg(2.*atan(.62*height/ray.length()))
	projected=clampf(close,8.,plain)*(1.-.48*pressure)
	if elapsed>RELEASE: projected=lerpf(projected,plain,smoothstep(RELEASE,END-.12,elapsed))
	eye.basis=framed
	eye.fov=projected
	if elapsed==0.: eye.reset_physics_interpolation()
