extends RefCounted
## A private sighting. Only the walking lens turns; body heading, story
## progress and other residents' cameras keep their ordinary owners.
signal ended
const Experience=preload("res://scripts/campaign/five_day_experience.gd")
const Voice=preload("res://scripts/dialogue/qwen_voice.gd")
const REACH={
	"GardenSmile":9.5, "Landing1":6., "NorthRoad":15., "GardenWest":9., "Promenade":9.,
	"Orange":12., "Parcel":9., "Laundry":9., "Keys":7., "Umbrella":10., "Optician":9.
}
const CLICK=.65
const RELEASE=2.87 # the printing shutter runs for 2.22 s
const END=3.34
# Seconds after the relay, centre and width of the crop on the *second*
# print. Lead the contact by the attack of each recorded prop, not a timer.
const CUTS={
	"GardenSmile":{"at":.87,"crop":Vector3(.456,.504,.52),"sound":"lung_teeth","lead":.04,"pitch":1.04},
	"Landing1":{"at":1.17,"crop":Vector3(.416,.51,.51),"sound":"strike_silk","lead":.16,"pitch":1.08},
	"NorthRoad":{"at":.69,"crop":Vector3(.592,.448,.35),"sound":"strike_hush","lead":.14,"pitch":1.2},
	"GardenWest":{"at":.82,"crop":Vector3(.426,.428,.49),"sound":"lung_shutter","lead":.15,"pitch":1.14},
	"Promenade":{"at":1.06,"crop":Vector3(.453,.487,.51),"sound":"strike_hush","lead":.22,"pitch":.86},
	"Orange":{"at":.79,"crop":Vector3(.501,.621,.74),"sound":"lung_teeth","lead":.032,"pitch":.86},
	"Parcel":{"at":.93,"crop":Vector3(.54,.333,.51),"sound":"strike_carbon","lead":.09,"pitch":1.12},
	"Laundry":{"at":.94,"crop":Vector3(.515,.413,.58),"sound":"strike_guywire","lead":.14,"pitch":1.35},
	"Keys":{"at":.76,"crop":Vector3(.641,.257,.43),"sound":"strike_pinhole","lead":.44,"pitch":1.05},
	"Umbrella":{"at":1.03,"crop":Vector3(.52,.442,.48),"sound":"strike_silk","lead":.18,"pitch":.96},
	"Optician":{"at":.71,"crop":Vector3(.266,.444,.43),"sound":"strike_motor","lead":.12,"pitch":1.14}
}
const FULL=Vector3(0,0,1)
var sign_key=""
var seen={}
var wait=0.
var active=false
var face: MeshInstance3D
var elapsed=0.
var base=Basis.IDENTITY
var framed=Basis.IDENTITY
var plain=0.
var projected=0.

func quiet(p) -> bool:
	if not p.shoulder.allowed(p) or p.shoulder.applied or p.study.held or p.study.phase>0.: return false
	if p.view_running or not p.grounded or p.crouching or p.badge or p.hold_progress>0.: return false
	if p.turn_phase<1. or p.inventory.busy(p) or p.carrying_cargo() or p.game.hud.rules_visible: return false
	var c=p.game.campaign
	if is_instance_valid(c.slap.palm) and c.slap.palm.visible: return false
	var weather=c.five_day.rain.weather
	if not is_instance_valid(weather) or not weather.stable(p) or is_instance_valid(weather.active): return false
	if Voice.active_players>0 or (weather.clock and weather.clock.stop_at>=0): return false
	return c.five_day.exchange.line().is_empty() and Experience.undisturbed(c.public)

func visible(p,panel: MeshInstance3D) -> bool:
	if not is_instance_valid(panel) or not panel.is_visible_in_tree(): return false
	if panel.material_override.get_shader_parameter("backlight")<=0.: return false
	var eye=p.camera.global_position
	var ray=panel.global_position-eye
	var dist=ray.length()
	var normal=panel.global_basis.z
	if dist<1.5 or dist>REACH[str(panel.get_parent().name)]+.6 or -normal.dot(ray)<.56*dist: return false
	# Leave room for the last walking step while the body brakes.
	if not active:
		if dist>REACH[str(panel.get_parent().name)] or -normal.dot(ray)<.62*dist: return false
		if -p.camera.global_basis.z.dot(ray)<.38*dist: return false
	return p.game.clear_line(eye,panel.global_position+normal*.035)

func release():
	if is_instance_valid(face):
		face.material_override.set_shader_parameter("cue",-1.)
		face.material_override.set_shader_parameter("contact_crop",FULL)
	ended.emit()
	active=false
	face=null
	sign_key=""
	wait=18.

# A single short rush, then the print sinks back into its original frame.
# Only the bedding ad strikes twice, on its two existing palm impressions.
static func rush(age: float) -> float:
	return smoothstep(-.09,0.,age)*(1.-.27*smoothstep(.045,.17,age))*(1.-smoothstep(.18,.55,age))

func contact(p,previous: float) -> float:
	var cut=CUTS[sign_key]
	var age=elapsed-CLICK-cut.at
	var before=previous-CLICK-cut.at
	var sound=p.game.sound
	# Pull the beds away, not the dialogue, nearby warnings or SFX bus.
	if age<.06: sound.hold_breath(.78*smoothstep(.08,.61,elapsed))
	if before < -cut.lead and age >= -cut.lead and age<.09:
		sound.effect(cut.sound,-13.,cut.pitch,ended)
	if before < -.035 and age >= -.035 and age<.15:
		sound.effect("lung_chest",-10.5,1.08,ended)
		sound.effect("lung_filament",-16.,.84,ended)
	if before<.26 and age>=.26 and age<.44:
		sound.effect("attack_breath",-16.,.87 if sign_key!="Laundry" else 1.18,ended)
	var crop: Vector3=cut.crop
	var weight=rush(age)
	if sign_key=="Landing1":
		if before<.44 and age>=.44 and age<.58:
			sound.effect("attack_hit",-10.,.81,ended)
		# Cross to the second hand while the first impression recedes.
		var hand=smoothstep(.24,.44,age)
		crop.x=lerpf(crop.x,.696,hand)
		weight=maxf(weight*(1.-hand),rush(age-.47))
	if not p.game.horror_fx: weight=0.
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
		if active: release()
		return
	if not active:
		if seen.size()==REACH.size(): return
		wait-=dt
		if wait>0.: return
		wait=.15
		if not p.shoulder.allowed(p) or not is_instance_valid(p.game.campaign.map): return
		var map=p.game.campaign.map
		for key in REACH:
			if seen.has(key): continue
			var box=map.get_node_or_null("DistrictScreens/"+key)
			if not box: box=map.get_node_or_null("StreetAds/"+key)
			if not box or p.global_position.distance_squared_to(box.global_position)>pow(REACH[key]+1.,2): continue
			var panel=box.get_node("Enamel")
			if not visible(p,panel) or not quiet(p): continue
			active=true
			face=panel
			sign_key=key
			elapsed=0.
			break
		if not active: return
	elif p.shoulder.applied or not visible(p,face):
		release(); return
	var previous=elapsed
	elapsed+=dt
	if elapsed>=END:
		release(); return
	var eye=p.camera
	var ray=face.global_position-eye.global_position
	p.free_look_presented=false
	var weather=p.game.campaign.five_day.rain.weather
	weather.wait=maxf(weather.wait,2.)
	if previous<CLICK and elapsed>=CLICK:
		seen[sign_key]=true
		p.game.sound.spatial("switch",face.global_position,-12)
	face.material_override.set_shader_parameter("cue",maxf(0.,elapsed-CLICK))
	var pressure=contact(p,previous)
	var out=smoothstep(RELEASE,END,elapsed)
	var turn=smoothstep(0.,.46,elapsed)*(1.-out)
	var zoom=smoothstep(.19,.64,elapsed)*(1.-smoothstep(RELEASE,END-.12,elapsed))
	base=eye.basis
	plain=eye.fov
	framed=base.slerp(Basis.looking_at(p.global_basis.inverse()*ray,Vector3.UP),turn)
	var span=eye.get_viewport().get_visible_rect().size
	var height=maxf(face.mesh.size.y,face.mesh.size.x*span.y/span.x)
	var close=rad_to_deg(2.*atan(.62*height/ray.length()))
	projected=lerpf(plain,clampf(close,8.,plain),zoom)
	projected*=1.-.32*pressure
	eye.basis=framed
	eye.fov=projected
