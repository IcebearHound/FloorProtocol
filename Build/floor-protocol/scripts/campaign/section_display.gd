extends RefCounted
## The slabs are vertically coincident. A non-shadowing fitting 30 cm
## under the ceiling on B3 must not wash the B2 ward floor from below.
## Only the open well needs both sets of lights at once. Physics, sensors
## and remote actors always remain in the simulation behind the closed slab.
const Grade=preload("res://scripts/campaign/section_grade.gd")
const Passage=preload("res://scripts/campaign/safe07_walk.gd")
const Fault=preload("res://scripts/campaign/safe07_fault.gd")
const Sheet=preload("res://scripts/campaign/section_sheet.gd")
const SPAN=29.
var lamps: Array=[]
var active: Array=[]
var selected: Array=[]
var sheets: Array=[]
var focus=Vector3.INF
var compatibility=false
var budget=0.
var room_lights={}
var finishes=[]
var practicals={}
var air: Environment
var normal_air: Environment
var feed=1.
var settled=""
var last_time=-INF
var last_power=false
var made_at=-INF
var last_signals=Vector4i(-1,-1,-1,-1)

# A separate battery ballast, not a dimmer on every ceiling fixture.
static func reserve(branch: String,hall: bool,index: int) -> float:
	match branch:
		"landing": return .145
		"lock": return .115
		"bed","phone","sensor": return .055
		"slide","negative": return .083
		"tube","vault":
			if index%3==0: return .115 if hall else .068
	return 0.

static func battery_ink(key: String) -> float:
	match key:
		"Lamp","AtrGlow","Terrazzo","Linoleum": return 0.
		"Dial","Beacon","AtrSignal","AtrPulse","AtrPilot": return .38
		"AtrWay","AtrRoute","AtrDatum","AtrDatumShift","AtrCores","ReturnSign": return .24
		"AtrCall","AtrFeed","AtrVideo","AtrOptics","Xray": return .12
	return .065

static func collect_finishes(sheet) -> Array:
	var rails=[]
	for key in sheet.paints:
		var paint=sheet.paints[key]
		if paint.shader==Sheet.Surface and Sheet.Stock.TABLE[key][3]>0.:
			rails.append({"paint":paint,"reserve":battery_ink(key),"cuts":sheet.frame_inks.get_or_add(key,{})})
	return rails

static func set_finishes(rails: Array,value: float):
	for rail in rails:
		var output=Vector3.ONE*lerpf(rail.reserve,1.,value)
		rail.paint.set_shader_parameter("exposure",output)
		for frame in rail.cuts: rail.cuts[frame].set_shader_parameter("exposure",output)

func install(world):
	compatibility=RenderingServer.get_current_rendering_method()=="gl_compatibility"
	lamps=world.fixtures
	sheets=world.layout.floors
	var atmosphere=world.get_node("Floor07/Atmosphere")
	normal_air=atmosphere.environment
	air=normal_air.duplicate()
	atmosphere.environment=air
	world.visibility_changed.connect(reset_supply)
	for floor_node in sheets:
		var level=sheets.find(floor_node)+1
		var banks={}
		finishes.append_array(collect_finishes(floor_node))
		for light in floor_node.get_node("Circuit").get_children():
			var p=light.global_position
			var q=Vector3(p.x,Grade.datum(level)+.65,p.z)
			var room=world.layout.at(q)
			var branch=String(light.get_meta("circuit"))
			if branch=="cab": continue
			var bank=Vector2i(room.ch,level) if branch=="tube" and room.hall else room.id
			var index=banks.get(bank,0)
			if branch=="tube" or branch=="vault": banks[bank]=index+1
			var record={"light":light,"color":light.light_color,"base":light.light_energy,
				"reserve":reserve(branch,room.hall,index),
				"cut":p.distance_to(Fault.LIFT)*.005,
				"pickup":minf(2.4,p.distance_to(world.targets.power.position)*.032),
				"level":level,"where":p,"pos":q,"channel":room.ch,"hall":room.hall,
				"well":branch=="landing","tube":branch=="tube","room":room.id}
			if branch=="tube":
				record["diffuser"]=floor_node.diffusers[floor_node.ceiling_key(light.position)]
				record["last_output"]=Vector3.INF
			if not room_lights.has(room.id): room_lights[room.id]=[]
			room_lights[room.id].append(record)
			light.light_cull_mask&=~Passage.VIEW
			light.shadow_enabled=false
			light.omni_shadow_mode=OmniLight3D.SHADOW_CUBE if compatibility else OmniLight3D.SHADOW_DUAL_PARABOLOID
			light.shadow_bias=.041
			light.shadow_normal_bias=1.12
			light.distance_fade_shadow=6.4
			light.visible=false
			lamps.append(record)

func reset_supply():
	# A hidden preloaded world can be reused for a different checkpoint.
	last_time=-INF
	last_power=false
	made_at=-INF
	settled=""
	last_signals=Vector4i(-1,-1,-1,-1)
	focus=Vector3.INF
	if feed!=1.: set_feed(1.)

func practical(light: OmniLight3D):
	practicals[light]=light.light_energy

func set_feed(value: float):
	feed=value
	air.ambient_light_energy=normal_air.ambient_light_energy*lerpf(.18,1.,value)
	air.fog_light_energy=normal_air.fog_light_energy*lerpf(.14,1.,value)
	air.volumetric_fog_ambient_inject=normal_air.volumetric_fog_ambient_inject*lerpf(.2,1.,value)
	air.background_energy_multiplier=normal_air.background_energy_multiplier*lerpf(.16,1.,value)
	air.reflected_light_source=Environment.REFLECTION_SOURCE_DISABLED if value<.5 else normal_air.reflected_light_source
	set_finishes(finishes,value)
	for light in practicals:
		light.light_energy=practicals[light]*value

# Only the campaign car has an intact utility supply before its trip.
# Independent games and old checkpoints have no arrival sequence at all.
func supply(s: Dictionary) -> bool:
	var now=float(s.get("elapsed",0.))
	var powered=bool(s.get("power_done",false))
	var grid=not Grade.on_site(s) or Fault.on_grid(s)
	if not powered or now<last_time: made_at=-INF
	elif not last_power and now-last_time<.65: made_at=now
	last_power=powered
	last_time=now
	var age=Fault.since_trip(s) if s.has("intake_arrival") else Fault.GUIDE_DELAY
	var recovery=now-made_at if powered else 0.
	var mode=""
	if grid or (powered and recovery>=3.): mode="on"
	elif not powered and age>=2.: mode="battery"
	if mode!="" and mode==settled: return false
	var flush=settled!="" or mode!=""
	settled=mode
	var load_line=1.
	if not grid:
		load_line=smoothstep(.35,1.3,recovery) if powered else 1.-smoothstep(.04,.19,age)
	if feed!=load_line: set_feed(load_line)
	# The per-branch wave lasts only through the contactor stroke. No
	# scene-tree searches or writes to settled materials on ordinary frames.
	for item in lamps:
		var t=age-item.cut
		var loss=0.
		if not grid:
			loss=1.-smoothstep(item.pickup,item.pickup+.53,recovery) if powered else smoothstep(.0,.135,t)
		var standby=1. if powered else smoothstep(.44,1.07,t)
		item.feeder=lerpf(1.,item.reserve*standby,loss)
		var warm=item.well or item.room=="elevator"
		item.backup_tint=item.color.lerp(Color("ffac67") if warm else Color("b6ceff"),loss*.77)
	return flush

# A fixed camera in the stairwell, a spectator and a crouched player all
# use their own eye position. The camera crosses a landing before the feet.
func choose(eye: Vector3):
	var point=Vector2(eye.x,eye.z)
	var main=Grade.number(eye-Vector3.UP*1.36)
	var adjacent={}
	for well in Grade.WELLS:
		if main<well.first or main>well.last: continue
		if not Grade.region(well).grow(9.).has_point(point): continue
		for deck in range(well.first,well.last+1):
			if deck!=main and absi(main-deck)<=1: adjacent[deck]=true
	if Grade.in_car(point,7.5)!=-1 and main<=3:
		for i in range(1,4):
			if i!=main and absi(main-i)<=1: adjacent[i]=true
	for idx in sheets.size():
		var show=idx+1==main or adjacent.has(idx+1)
		if sheets[idx].visible!=show: sheets[idx].visible=show
	var candidates=[]
	active.clear()
	for item in lamps:
		var distance=eye.distance_squared_to(item.where)
		var use=distance<=SPAN*SPAN and (item.level==main or (item.well and adjacent.has(item.level) and distance<144.))
		if item.light.visible!=use: item.light.visible=use
		if not use: continue
		active.append(item)
		if distance<43. and item.base>.6 and item.light.omni_range>3.8 and item.get("feeder",1.)>0.:
			item["score"]=distance*(.68 if item.light.shadow_enabled else 1.)
			candidates.append(item)
	candidates.sort_custom(func(a,b): return a.score<b.score)
	var picked=[]
	for i in mini(candidates.size(),2 if compatibility else 4): picked.append(candidates[i].light)
	for light in selected:
		if not light in picked: light.shadow_enabled=false
	for light in picked:
		if not light.shadow_enabled: light.shadow_enabled=true
	selected=picked
	focus=eye

func step(game,clock: float,delta: float):
	var s=game.state
	var camera=game.get_viewport().get_camera_3d()
	if not camera: return
	var flush=supply(s)
	var eye=camera.global_position
	budget-=delta
	if flush or eye.distance_squared_to(focus)>6.25 or (budget<=0. and eye.distance_squared_to(focus)>.24):
		choose(eye)
		budget=.12
	var warning=game.phase=="playing" and not s.is_empty() and game.is_yellow()
	var tests=s.get("lamp_tests",{})
	var elapsed=float(s.get("elapsed",0.))
	var surge=s.get("surge_until",0.)>elapsed
	var blackout=s.get("blackout",false)
	# Far diffusers are visible through glass even when their light is culled.
	# End a test on that lens even if the observer has since changed floors.
	var channels=0
	for ch in tests:
		if float(tests[ch])>elapsed: channels|=1<<int(ch)
	var blink=surge and sin(clock*9.)>.1
	var signals=Vector4i(channels,int(warning),int(blackout),int(surge)+int(blink))
	var refresh=flush or signals!=last_signals
	last_signals=signals
	for item in (lamps if refresh else active):
		var lamp=item.light
		var tint=Color("e9af57") if warning and item.hall else item.backup_tint
		var power=item.feeder*float(item.get("anomaly",1.))
		if float(tests.get(item.channel,0.))>elapsed:
			tint=Color("f0f2ff")
			power=lerpf(.16,2.2,feed)
		if blackout and (item.hall or item.room=="elevator"):
			tint=Color("b45845")
			power=minf(power,.14) if feed>=.99 else minf(power,.036)
		if surge and item.channel==3: power*=.04 if blink else .42
		if lamp.light_color!=tint: lamp.light_color=tint
		if not is_equal_approx(lamp.light_energy,item.base*power): lamp.light_energy=item.base*power
		if item.tube:
			# A dead fluorescent should not retain its old white halo. The
			# common rail still supplies signs and non-switchable lamps.
			var output=Vector3(tint.r,tint.g,tint.b)*power
			if output!=item.last_output:
				item.diffuser.set_shader_parameter("exposure",output)
				item.last_output=output
