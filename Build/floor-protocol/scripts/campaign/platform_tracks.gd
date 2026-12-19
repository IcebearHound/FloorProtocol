extends "res://scripts/campaign/field_hardware.gd"
## The painted transfer route belongs to the original B10 platform.
## Desk fittings use the counter frame in either layout.
var tiles: ShaderMaterial
var bays=[]
var shadow_light: OmniLight3D
var last_side=""
var print_behind_car: MeshInstance3D

func install(e,desk: Vector3):
	position=desk
	# Brackets use the existing posts, not a wall across the usable aisle.
	plate(self,Vector3(0,2.441,-.557),Vector3(4.13,.049,.887),CAST)
	plate(self,Vector3(0,2.466,-.126),Vector3(4.14,.084,.04),PAINT)
	for side in [-1,1]:
		var x=side*1.2
		plate(self,Vector3(x,.374,-.016),Vector3(1.29,.602,.049),INK)
		plate(self,Vector3(x,.377,.011),Vector3(1.24,.557,.018),TEAL)
		plate(self,Vector3(x,.173,.023),Vector3(1.23,.03,.009),GOLD)
		plate(self,Vector3(x-.413,.413,.024),Vector3(.29,.313,.015),PAPER)
		if side==1:
			for size in [Vector3(.204,.065,.009),Vector3(.065,.204,.009)]:
				plate(self,Vector3(x-.413,.413,.034),size,WIRE)
		else:
			print_on(self,Vector3(x-.413,.413,.035),"07",.182,INK)
		print_on(self,Vector3(x+.132,.428,.023),"医 务" if side==1 else "值 守",.16)
		plate(self,Vector3(x+.127,.28,.023),Vector3(.644,.011,.009),TRIM)
		for xx in [-.574,.574]:
			for y in [.123,.601]:
				plate(self,Vector3(x+xx,y,.026),Vector3(.024,.024,.01),TRIM)
		var rail=Vector3(side*1.86,2.21,-.666)
		plate(self,rail,Vector3(.032,.041,.81),TRIM)
		plate(self,rail+Vector3(0,0,-.354),Vector3(.127,.387,.034),CAST)
		for y in [2.073,2.346]:
			plate(self,Vector3(side*1.86,y,-.219),Vector3(.067,.012,.019),TRIM)
	shadow_light=light(self,Vector3(-2.38,1.56,-1.76),Color("73cabc"),0.,2.6)
	if e.Space.active(e.c): return
	var platform=MeshInstance3D.new()
	var plane=PlaneMesh.new()
	plane.size=Vector2(52.8,7.76)
	platform.mesh=plane
	tiles=ShaderMaterial.new()
	tiles.shader=preload("res://shaders/yellow_line.gdshader")
	tiles.set_shader_parameter("turn",e.entry.x-desk.x)
	platform.material_override=tiles
	platform.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(platform)
	platform.position=Vector3(17.,-.018,-.92)
	for x in [4.,12.5,21.5,e.entry.x-desk.x]:
		var end=x>29.
		var beam=mount(self,Vector3(x,2.862,-.52),-PI*.5)
		for side in [-1,1]:
			plate(beam,Vector3(side*.664,1.,0),Vector3(.025,1.8,.025),CAST)
		plate(beam,Vector3.ZERO,Vector3(1.64,.419,.089),INK)
		plate(beam,Vector3(-.547,0,.05),Vector3(.487,.35,.012),GOLD)
		print_on(beam,Vector3(-.547,0,.061),"07",.237,INK)
		var boarding=print_on(beam,Vector3(.245,0,.059),"登车   ←" if end else "登车   ↑",.185)
		preload("res://scripts/campaign/scene_wayfinding.gd").letter(boarding)
		var tube=lit(plate(beam,Vector3(0,-.219,0),Vector3(1.38,.027,.067),CAST),GOLD)
		var bulb=light(beam,Vector3(0,-.394,0),Color("ffd7a5"),.34,4.4)
		bays.append([tube,bulb])
	light(self,Vector3(-3.31,1.94,1.73),Color("b4cfcb"),.46,4.31)

func sync(e,f: Dictionary,s: Dictionary,now: float):
	# The same line that brings the shadow to the door leaves a handset
	# hanging in the print behind the car. No independent timer or save.
	if tiles and f.event=="E-02":
		if not print_behind_car: print_behind_car=e.c.map.get_node_or_null("B10Concourse/Handset")
		if print_behind_car: print_behind_car.visible=s.get("line",{}).get("invited",false)
	if f.event!="E-02" or s.get("boarded",false):
		shadow_light.light_energy=0.
		return
	var phase=e.Call.phase(f,now)
	var onward=f.done.has("medical")
	var invited=s.get("line",{}).get("invited",false)
	if tiles:
		tiles.set_shader_parameter("wet",float(not phase.is_empty()))
		tiles.set_shader_parameter("trail",float(invited))
		tiles.set_shader_parameter("onward",float(onward))
		tiles.set_shader_parameter("pulse",fmod(now*2.88,7.2))
		for bay in bays:
			bay[0].emission_energy_multiplier=1.54 if onward else .094
			bay[1].light_energy=.93 if onward else .21
	# One figure, never a new passenger. The phone hides his departure.
	var ghost=e.route.phantom
	var waiting=phase=="incoming" and not (e.c.modal_key=="five_evac_record" and e.c.panel.visible and e.record_key=="five_evac_phone")
	var ahead=invited and onward and not f.done.has("train") and tiles!=null
	var side="counter" if waiting else "train" if ahead else ""
	ghost.visible=not side.is_empty()
	ghost.moving=false
	shadow_light.light_energy=.73 if waiting else 0.
	if tiles: tiles.set_shader_parameter("caller",float(waiting))
	if side==last_side: return
	last_side=side
	if not ghost.visible: return
	ghost.position=e.entry+Vector3(1.59,-.091,.963) if ahead else position+Vector3(-2.31,-.044,-1.12)
	ghost.rotation=Vector3(0.,-.96 if ahead else .54,.08 if ahead else -.135)
	e.c.game.sound.spatial("step",ghost.global_position,-12)
