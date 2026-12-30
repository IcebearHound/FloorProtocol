extends RefCounted
## The slabs are vertically coincident. A non-shadowing fitting 30 cm
## under the ceiling on B3 must not wash the B2 ward floor from below.
## Only the open well needs both sets of lights at once. Physics, sensors
## and remote actors always remain in the simulation behind the closed slab.
const Grade=preload("res://scripts/campaign/section_grade.gd")
const Passage=preload("res://scripts/campaign/safe07_walk.gd")
const SPAN=29.
var lamps: Array=[]
var active: Array=[]
var selected: Array=[]
var sheets: Array=[]
var focus=Vector3.INF
var compatibility=false
var budget=0.
var room_lights={}

func install(world):
	compatibility=RenderingServer.get_current_rendering_method()=="gl_compatibility"
	lamps=world.fixtures
	sheets=world.layout.floors
	for floor_node in sheets:
		var level=sheets.find(floor_node)+1
		for light in floor_node.get_node("Circuit").get_children():
			var p=light.global_position
			var q=Vector3(p.x,Grade.datum(level)+.65,p.z)
			var room=world.layout.at(q)
			var branch=String(light.get_meta("circuit"))
			if branch=="cab": continue
			var record={"light":light,"color":light.light_color,"base":light.light_energy,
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
		if distance<43. and item.base>.6 and item.light.omni_range>3.8:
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
	var camera=game.get_viewport().get_camera_3d()
	if not camera: return
	var eye=camera.global_position
	budget-=delta
	if eye.distance_squared_to(focus)>6.25 or (budget<=0. and eye.distance_squared_to(focus)>.24):
		choose(eye)
		budget=.12
	var s=game.state
	var warning=game.phase=="playing" and not s.is_empty() and game.is_yellow()
	var tests=s.get("lamp_tests",{})
	var elapsed=float(s.get("elapsed",0.))
	var surge=s.get("surge_until",0.)>elapsed
	var blackout=s.get("blackout",false)
	for item in active:
		var lamp=item.light
		var tint=Color("e9af57") if warning and item.hall else item.get("backup_tint",item.color)
		var power=float(item.get("feeder",1.))*float(item.get("anomaly",1.))
		if float(tests.get(item.channel,0.))>elapsed:
			tint=Color("f0f2ff")
			power=2.2
		if blackout and (item.hall or item.room=="elevator"):
			tint=Color("b45845")
			power=.14
		if surge and item.channel==3: power*=.04 if sin(clock*9.)>.1 else .42
		if lamp.light_color!=tint: lamp.light_color=tint
		if not is_equal_approx(lamp.light_energy,item.base*power): lamp.light_energy=item.base*power
		if item.tube:
			# A dead fluorescent should not retain its old white halo. The
			# common rail still supplies signs and non-switchable lamps.
			var output=Vector3(tint.r,tint.g,tint.b)*power
			if output!=item.last_output:
				item.diffuser.set_shader_parameter("exposure",output)
				item.last_output=output
