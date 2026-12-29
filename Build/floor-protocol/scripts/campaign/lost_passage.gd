extends "res://scripts/campaign/breath_lens.gd"
## A rolling 3D set. Only this camera is folded; the original listener,
## field of view, party, collision and cover animation all remain in town.
const Path=preload("res://scripts/campaign/lost_stride.gd")
const Bay=preload("res://scripts/campaign/lost_architecture.gd")
const Guest=preload("res://scripts/campaign/airless.gd")
const Hand=preload("res://scripts/campaign/extra_hand.gd")
const Fit=preload("res://scripts/campaign/field_hardware.gd")
const Motion=preload("res://scripts/pad_motion.gd")
const PALE=Color("f7e9cf")
const RED=Color("fc5327")
const COOL=Color("9bd3cc")
const SUN=Color("ffb45e")
const H=Path.RISE*8.
const SPAN=[Vector3(0.,H,-Path.FLIGHT),Vector3(0.,0.,-Path.BLOCK),Vector3(0.,Path.SHAFT,0.)]
var cells=[]
var base_section=0
var last_power=-1.
var last_turn=-1.
var blink: ColorRect
var street: ShaderMaterial
var shadow: Guest
var bus: Node3D
var headlights=[]
var palms=[]
var face: MeshInstance3D
var key_light: OmniLight3D
var far_light: OmniLight3D
var caption: Label
var escape: Label
var first=true
var last=0
var foot_last=0
var echo=0.
var closing=false
var engine=false
var cues=Path.CueClock.new()
var crest=0.
var response=0.
var light=0.
var departure=0.
var loading
var covered_street: Viewport

func rest_street(opaque: bool):
	# Only the traveller's main 3D pass is behind the full-screen image.
	# Keep the listener, physics, CCTV and the passage's own world alive.
	var view=get_viewport()
	if not opaque or not window.is_visible_in_tree() or not window.get_rect().encloses(view.get_visible_rect()):
		restore_street()
		return
	if is_instance_valid(covered_street) or not is_instance_valid(loading) or loading.background_paused: return
	if view.disable_3d: return
	covered_street=view
	view.disable_3d=true

func restore_street():
	if not is_instance_valid(covered_street): return
	# As with the monitor hood, a loading screen that arrived over this
	# view must restore the pre-passage state, not our temporary flag.
	if is_instance_valid(loading) and loading.background_paused:
		loading.previous_disable_3d=false
	elif not is_instance_valid(loading) or not is_instance_valid(loading.game) or loading.game.phase!="closing":
		covered_street.disable_3d=false
	covered_street=null

func display(shown: bool):
	if not shown: restore_street()
	if visible==shown: return
	visible=shown
	room.render_target_update_mode=SubViewport.UPDATE_ALWAYS if shown else SubViewport.UPDATE_DISABLED

func _exit_tree():
	restore_street()

func install(kind: int,fov: float,shoes_mesh: Mesh=null):
	var trace=preload("res://scripts/campaign/loading_trace.gd").new("lost/"+Path.FACTS[kind])
	open("LostPassage",36)
	# A brief drop in exposure between the two images, not a black cut.
	blink=ColorRect.new()
	blink.mouse_filter=Control.MOUSE_FILTER_IGNORE
	blink.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	blink.color=Color("04090b")
	add_child(blink)
	move_child(blink,0)
	eye.fov=clampf(fov,56.,89.)
	eye.near=.035
	var env=eye.environment
	env.background_color=[Color("0c1416"),Color("182d36"),Color("0e1819")][kind]
	env.ambient_light_color=Color("9cafb9")
	env.ambient_light_energy=[.33,.28,.32][kind]
	env.fog_enabled=true
	env.fog_light_color=[Color("364e4f"),Color("395661"),Color("2e494b")][kind]
	env.fog_light_energy=.42
	env.fog_density=[.104,.074,.223][kind]
	env.fog_sky_affect=.72
	env.fog_aerial_perspective=0.
	env.fog_height_density=0.
	trace.mark("viewport")
	var architecture=Bay.new()
	var pavement: PlaneMesh
	var kit=Fit.new()
	match kind:
		Path.STAIR:
			architecture.flight()
			if shoes_mesh==null:
				var felt=Bay.new()
				felt.slippers()
				shoes_mesh=felt.bake()
			shadow=Guest.new()
			set_root.add_child(shadow)
			shadow.build(3)
			shadow.rotation.z=PI
			shadow.scale=Vector3.ONE*.82
		Path.ROAD:
			architecture.street()
			pavement=PlaneMesh.new()
			pavement.size=Vector2(4.46,Path.BLOCK)
			street=ShaderMaterial.new()
			street.shader=preload("res://shaders/lost_road.gdshader")
			street.set_shader_parameter("stone",Bay.CONCRETE)
			make_bus(kit)
		Path.LADDER:
			architecture.shaft()
			make_hands()
	trace.mark("geometry_and_cast")
	var mesh=architecture.bake()
	trace.mark("surfaces")
	var radius=[4,3,5][kind]
	for index in range(-radius,radius+1):
		var cell=MeshInstance3D.new()
		cell.mesh=mesh
		cell.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		cell.position=SPAN[kind]*index
		room.add_child(cell)
		var lamps=[]
		var pair: MeshInstance3D
		match kind:
			Path.STAIR:
				pair=MeshInstance3D.new()
				pair.mesh=shoes_mesh
				pair.position=Vector3(.745,H+.05,-2.86)
				cell.add_child(pair)
				kit.print_on(cell,Vector3(0,H+2.46,-3.10),"一 楼 半",.245,PALE)
				var room_number=kit.print_on(cell,Vector3(1.002,H+1.534,-Path.RUN-.68),"107",.127,Bay.SOOT)
				room_number.rotation.y=-PI*.5
				lamps.append(kit.light(cell,Vector3(.25,H+2.19,-2.71),Color("ffcb87"),1.49,4.26))
				lamps.append(kit.light(cell,Vector3(-1.16,H+1.26,-2.37),COOL,.65,2.56))
			Path.ROAD:
				var road=MeshInstance3D.new()
				road.mesh=pavement
				road.material_override=street
				road.position.z=-Path.BLOCK*.5
				cell.add_child(road)
				for s in [-1,1]:
					var z=-Path.STOP+s*2.59
					for ink in [kit.print_on(cell,Vector3(3.66,1.8,z),"槐 荫 里",.29,PALE),
							kit.print_on(cell,Vector3(3.67,1.42,z),"下一站　槐荫里",.174,COOL),
							kit.print_on(cell,Vector3(2.18,2.22,-Path.STOP+2.84+s*.094),"07",.43,Bay.SOOT),
							kit.print_on(cell,Vector3(2.18,1.211,-Path.STOP+2.84+s*.062),"候\n车",.242,PALE)]:
						if s<0: ink.rotation.y=PI
				var line=kit.print_on(cell,Vector3(2.04,2.712,-Path.STOP),"槐 荫 里　　　HUAIYINLI",.141,PALE)
				line.rotation.y=-PI*.5
				lamps.append(kit.light(cell,Vector3(3.16,2.24,-Path.STOP),COOL,2.31,4.96))
				lamps.append(kit.light(cell,Vector3(-.67,4.57,-4.9),SUN,3.82,8.2))
				lamps.append(kit.light(cell,Vector3(1.91,1.48,-Path.STOP+2.89),RED,1.03,3.57))
			Path.LADDER:
				kit.print_on(cell,Vector3(.056,-.141,-.797),"−07 m",.104,Bay.SOOT)
				lamps.append(kit.light(cell,Vector3(-.28,.98,-.68),COOL,.49,1.59))
				lamps.append(kit.light(cell,Vector3(.31,1.03,-.67),RED,.39,1.51))
		var energy=PackedFloat32Array()
		for bulb in lamps: energy.append(bulb.light_energy)
		cells.append({"node":cell,"index":index,"lamps":lamps,"pair":pair,"energy":energy,"gain":-1.})
	kit.free()
	key_light=lamp(Vector3.ZERO,PALE,0.,[3.9,6.,2.6][kind])
	far_light=lamp(Vector3.ZERO,SUN,0.,[4.7,8.,2.9][kind])
	caption=line_at(.802,23,PALE)
	escape=line_at(.914,17,Color("bbc9c8"))
	lens.set_shader_parameter("wet",.63 if kind==Path.ROAD else .0)
	grade(0.,0.,0.,0.)
	trace.mark("bays_and_lights")

func line_at(y: float,size: int,dye: Color) -> Label:
	var line=Label.new()
	line.mouse_filter=Control.MOUSE_FILTER_IGNORE
	line.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
	line.vertical_alignment=VERTICAL_ALIGNMENT_CENTER
	line.add_theme_font_override("font",Fit.FONT)
	line.add_theme_font_size_override("font_size",size)
	line.add_theme_color_override("font_color",dye)
	line.add_theme_color_override("font_outline_color",Color("070b0ed4"))
	line.add_theme_constant_override("outline_size",5)
	add_child(line)
	line.anchor_top=y; line.anchor_bottom=y
	line.anchor_left=0.; line.anchor_right=1.
	line.offset_top=-26; line.offset_bottom=26
	return line

func make_bus(kit):
	bus=Node3D.new()
	room.add_child(bus)
	var shell=Bay.new()
	shell.night_bus()
	shell.mount(bus,"LastBus",1,54.)
	kit.print_on(bus,Vector3(0,2.975,5.178),"07　槐荫里 → 槐荫里",.153,SUN)
	kit.print_on(bus,Vector3(0,.72,5.155),"0 7 0 7",.073,Bay.SOOT)
	# The same passenger, head tilted at exactly the same angle, eight times.
	for i in 8:
		var rider=Guest.new()
		bus.add_child(rider)
		rider.build(1,true)
		rider.position=Vector3(.811,.2,4.4-i*1.26)
		rider.rotation.y=PI*.5
		rider.pose(3.2,.18,.45,0.)
	for x in [-.812,.812]:
		var head=lamp(Vector3.ZERO,PALE,0.,7.4)
		head.reparent(bus)
		head.position=Vector3(x,.96,5.57)
		headlights.append(head)
	shadow=Guest.new()
	set_root.add_child(shadow)
	shadow.build(1)
	shadow.rotation.y=-1.11
	bus.hide()

func make_hands():
	var cloth=Bay.new()
	cloth.sleeve()
	var sleeve_mesh=cloth.bake()
	face=Guest.part(set_root,"cranium")
	face.scale=Vector3.ONE*1.49
	for sign_x in [-1,1]:
		for inside in [true,false]:
			var hand=Hand.new()
			set_root.add_child(hand)
			hand.scale=Vector3(sign_x,1.,1.)*(1.08 if inside else 1.56)
			hand.flesh.set_shader_parameter("stain",Color("678684") if inside else Color("ffe8c7"))
			hand.flesh.set_shader_parameter("ambient",.22 if not inside else .11)
			if inside:
				var sleeve=MeshInstance3D.new()
				sleeve.mesh=sleeve_mesh
				hand.add_child(sleeve)
			palms.append(hand)

func stairs(view,t: float,phase: float):
	var height=minf(phase/Path.GOING,8.)*Path.RISE
	var reach=smoothstep(6.,27.,crest)*(1.-response)
	var far=7.64-5.32*reach
	var above=(Path.treads(phase+far)*Path.RISE-height)
	eye.position=Vector3(view.side,1.59,0.)
	var turned=smoothstep(8.1,12.1,crest)
	if last_turn!=turned:
		last_turn=turned
		for cell in cells: cell.pair.rotation.y=PI*(1.-turned)
	shadow.visible=crest>6.
	shadow.position=Vector3(-.46+.24*reach,above+3.17+1.91*response,-far)
	if shadow.visible: shadow.pose(t,reach*.86,reach,view.at*.48)
	key_light.position=eye.position+Vector3(0.,.21,-.3)
	key_light.light_color=COOL.lerp(SUN,light)
	key_light.light_energy=.44+light*2.1
	far_light.position=shadow.position+Vector3(.21,-1.56,.65)
	far_light.light_color=RED
	far_light.light_energy=reach*.61

func road(row,view,t: float,phase: float):
	eye.position=Vector3(view.side,1.62+smoothstep(2.,2.28,absf(view.side))*.082,0.)
	# Switch to the next stop midway between shelters, behind both
	# windbreaks. This also works when approaching the stop backwards.
	var wait=Path.stop_offset(phase)
	var near_stop=1.-smoothstep(4.6,Path.BLOCK*.5,absf(wait))
	shadow.visible=row.seen and row.out<0. and near_stop>0.
	if shadow.visible:
		shadow.position=Vector3(3.72,.088,wait-.84)
		shadow.pose(t,clampf(.2+response,0.,1.),response,t*.03)
	key_light.position=eye.position+Vector3(0,.36,-1.22)
	key_light.light_color=COOL.lerp(SUN,light)
	key_light.light_energy=.38+light*1.94
	far_light.position=Vector3(2.6,1.16,wait)
	far_light.light_color=RED
	far_light.light_energy=(.62+.21*sin(t*4.))*near_stop if row.seen else 0.
	# Only the host can call the bus. Keep its windows moving on the
	# same clock even if a rescue cuts the ride short mid-approach.
	var answer=row.answer
	if answer>=Path.BOARD: answer=minf(1.,answer+(t-row.t)/Path.BUS_TIME)
	var arriving=maxf(0.,(answer-Path.BOARD)/(1.-Path.BOARD))
	var passing=smoothstep(.025,.72,arriving)
	if passing<=0.:
		if bus.visible:
			bus.hide()
			street.set_shader_parameter("passing",0.)
		return
	bus.show()
	bus.position=set_root.position+Vector3(-.18,0.,-33.+31.7*passing+departure*departure*9.)
	for head in headlights: head.light_energy=passing*1.43
	street.set_shader_parameter("passing",passing*(1.-smoothstep(.05,.59,departure)))

func shaft(row,view,t: float):
	var sign_y=-1. if row.up else 1.
	eye.position=Vector3.ZERO
	var rising=smoothstep(1.3,6.7,absf(view.at))
	var reach=rising*(1.-response)
	var distance=3.04-2.19*reach+departure*3.3
	face.position=Vector3(.018*sin(1.5*t),sign_y*distance,-.396)
	face.rotation=Vector3(sign_y*1.17,.044*cos(t),.19*sin(t))
	Guest.Cast.pose(face,.27+.73*reach,0.,.064,.6)
	for i in 2:
		var sign_x=2*i-1
		# Alternate the grip over two rungs. The planted hand stays
		# on a bar in world space, even when the climb is reversed.
		var cycle=view.at/Path.RUNG+i
		var h=fposmod(cycle,2.)*.5
		var pick=smoothstep(.5,.98,h)
		var swing=sin(PI*pick)
		var own=palms[2*i]
		own.position=Vector3(sign_x*(.226+.041*swing),(pick-h)*2.*Path.RUNG-.079,-.599+.119*swing)
		own.rotation=Vector3(-.38-.37*swing,0,sign_x*.15)
		own.reach(t,.91-.65*swing,.35)
		var foreign=palms[2*i+1]
		foreign.position=Vector3(sign_x*.226,sign_y*(distance-.19+.047*sin(t*3.+i)),-.68+.154*reach)
		foreign.rotation=Vector3(.2,0.,PI if row.up==false else 0.)
		foreign.reach(t,.24+.46*reach,.77)
	key_light.position=Vector3(0.,-.09,.14)
	key_light.light_color=COOL.lerp(SUN,light)
	key_light.light_energy=.31+.76*light
	far_light.position=Vector3(0.,sign_y*(distance-.37),-.26)
	far_light.light_color=Color("ff6439")
	far_light.light_energy=.26+.41*reach

func place_bays(kind: int,section: int,phase: float,t: float):
	# Walk the private camera rig through static bays. At a seam only
	# the farthest bay moves; keep the whole ring near the origin on long walks.
	if absi(section-base_section)>32: base_section=section
	var here=section-base_section
	var offset=Vector3(0.,0.,-phase)
	if kind==Path.STAIR: offset.y=minf(phase/Path.GOING,8.)*Path.RISE
	elif kind==Path.LADDER: offset=Vector3(0.,phase,0.)
	var anchor=SPAN[kind]*here+offset
	var power=1.-smoothstep(.74,1.,sin(t*1.32))*smoothstep(.67,1.,sin(t*4.75))*.54
	if anchor==set_root.position and power==last_power: return
	if anchor!=set_root.position: set_root.position=anchor
	last_power=power
	var low=here-(cells.size()>>1)
	var centre=here+phase/Path.PERIOD[kind]
	for part in cells:
		if part.index<low or part.index>=low+cells.size():
			part.index=low+posmod(part.index-low,cells.size())
			part.node.position=SPAN[kind]*part.index
		var fade=1.-smoothstep(1.76,2.93,absf(part.index+.5-centre))
		var gain=power*fade if fade>.001 else 0.
		if part.gain==gain: continue
		part.gain=gain
		for i in part.lamps.size():
			var bulb=part.lamps[i]
			if bulb.visible!=(gain>0.): bulb.visible=gain>0.
			if gain>0.: bulb.light_energy=part.energy[i]*gain

func instructions(row) -> String:
	if row.out>=0.:
		if row.ending=="beam": return "这束光……是从外面照进来的。"
		if row.ending=="back": return ""
		return ["第七级。楼上的脚步还没停。","车里的人，怎么都长一个样？","它松手了。"][row.kind]
	if row.light>.1: return "有人在照我。"
	var late=row.t>17. or absf(row.at)>Path.PERIOD[row.kind]*3.4
	match row.kind:
		Path.STAIR:
			if row.answer>.02: return "还差 %d 级。"%maxi(1,ceili(7.*(1.-row.answer)))
			if late and not row.seen: return "楼上还有一双红拖鞋。上去看看。"
			if late: return "往下走七级，别跟着它上楼。"
			if row.seen: return "又是一楼半。拖鞋的鞋尖……朝下。"
		Path.ROAD:
			if row.answer>=Path.BOARD: return "车来了。看看车窗。"
			if row.seen and row.side>=Path.CANOPY: return "站住。等车。"
			if not row.seen and row.side>Path.LANE: return "这站不停。退回车道，再走一站。"
			if not row.seen and late: return "沿街往前，再走一站。"
			if late: return "走进红灯亮着的候车亭，停下等车。"
			if row.seen: return "下一站，怎么还是槐荫里？"
		Path.LADDER:
			if row.answer>0.: return "别松开视线。"
			if not row.seen and row.t>2.8:
				if Motion.active: return "左摇杆向上爬" if row.up else "左摇杆向下爬"
				return "按住 W 往上爬" if row.up else "按住 S 往下爬"
			if not row.seen and row.t>.56: return "盖板都合上了，怎么还在梯子上？"
			if late: return "停在梯子上，低头看着它。" if row.up else "停在梯子上，抬头看着它。"
			if row.seen: return "脚底下，谁还在爬？" if row.up else "头顶上，谁还在爬？"
	return ""

func contacts(sound,row,view,foot: int,dt: float):
	var lap=floori(absf(view.at)/Path.PERIOD[row.kind])
	if first:
		first=false
		sound.effect(["lung_joists","lung_wash","lift_seal"][row.kind],-17.,.85)
	if cues.fresh:
		foot_last=foot; last=lap; echo=0.
	if row.out>=0. and not closing:
		closing=true
		sound.effect("lung_drag" if row.kind==Path.LADDER else "metro_arrival" if row.kind==Path.ROAD and row.ending=="alone" else "sleeve_swish",-14.,.89)
	if row.kind==Path.ROAD and row.answer>=Path.BOARD and not engine:
		engine=true
		sound.effect("metro_chime",-17.,.67)
	sound.hold_breath(.78)
	if closing or engine: return
	if lap!=last:
		last=lap
		sound.effect(["locker_tap","lung_chest","lung_drip"][row.kind],-14.,.77)
	if foot!=foot_last:
		foot_last=foot
		sound.effect(["step_heavy","step_wet","step_metal"][row.kind],-17.,.83 if foot%2 else .95)
		echo=.43
	elif echo>0.:
		echo-=dt
		if echo<=0. and row.seen:
			sound.effect("lung_teeth" if row.kind==Path.LADDER else "step_scrape",-15.,.84)

func play(c,row: Dictionary,view: Dictionary,aim: Vector2,delta: float):
	var dt=clampf(delta,0.,.1)
	var part=cues.blend(row,dt,c.game.authority)
	var local_age=cues.age
	# Animate the reveal, never the puzzle state, hints or exit decision.
	crest=lerpf(crest,row.peak,part)
	response=lerpf(response,row.answer,part)
	departure=clampf(local_age-row.t,0.,Path.RETURN) if row.out>=0. else 0.
	light=lerpf(light,row.light,1.-exp(-dt*8.))
	var period=Path.PERIOD[row.kind]
	var section=floori(view.at/period)
	var phase=clampf(view.at-period*section,0.,period)
	place_bays(row.kind,section,phase,local_age)
	match row.kind:
		Path.STAIR: stairs(view,local_age,phase)
		Path.ROAD: road(row,view,local_age,phase)
		Path.LADDER: shaft(row,view,local_age)
	eye.rotation=Vector3(aim.y,aim.x,0.)
	var stride=Path.foot_phase(row.kind,view.at)
	if c.game.head_bob:
		eye.position.y+=sin(stride*TAU)*.016
		eye.position.x+=cos(stride*PI)*.024
	contacts(c.game.sound,row,view,floori(stride),dt)
	var weight=smoothstep(.02,.69,local_age)*(1.-smoothstep(.61,Path.RETURN,departure))
	# Wake the street at the start of the exit, while it is still covered.
	rest_street(weight==1. and row.out<0.)
	blink.modulate.a=sin(PI*weight)*[.47,.92,.78][row.kind]
	var pinch=.13+.43*(1.-weight)+.08*sin(local_age*2.)
	grade(local_age,pinch,.13,weight)
	caption.text=instructions(row)
	caption.modulate.a=weight
	escape.text="X　挣脱" if Motion.active else "Q　挣脱"
	escape.modulate.a=.83*smoothstep(2.1,3.7,local_age)*weight if row.out<0. else 0.
