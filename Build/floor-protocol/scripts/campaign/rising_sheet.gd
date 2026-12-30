extends MeshInstance3D
## The bed is the real rolling body from the clinic, not a second actor.
## Looking away lets a wrinkle sit all the way up. On the next glance the
## split is wider. Every camera sees its own imprint in the same sheet.
const FILM=preload("res://shaders/orderly_sheet.gdshader")
const LINEN=preload("res://scripts/campaign/ward_linen.gd")
const TRAVEL=11.1
var dye: ShaderMaterial
var facing=0.
var turns=0
var waiting=false
var out_of_sight=0.
var memory=0.
var first=true
var lift=0.
var parted=0.
var age=0.
var previous=-1.
var answer=false
var glow: OmniLight3D
var relay
var corridor: MeshInstance3D
var shade: ShaderMaterial

func mount(f: Dictionary):
	name="Unoccupied"
	var cloth=PlaneMesh.new()
	cloth.size=Vector2(1.26,2.97)
	cloth.subdivide_width=127
	cloth.subdivide_depth=103
	mesh=cloth
	custom_aabb=AABB(Vector3(-.71,.56,-1.54),Vector3(1.42,1.71,3.08))
	cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	gi_mode=GeometryInstance3D.GI_MODE_DISABLED
	set_meta("optical_only",true)
	dye=ShaderMaterial.new()
	dye.shader=FILM
	dye.set_shader_parameter("weave",LINEN.WEAVE)
	dye.set_shader_parameter("soaked",1. if f.world.get("backwash","")=="wet" else 0.)
	material_override=dye
	glow=OmniLight3D.new()
	glow.shadow_enabled=false
	glow.light_bake_mode=Light3D.BAKE_DISABLED
	glow.light_color=Color("bad5ff")
	glow.omni_range=1.71
	glow.light_energy=0.
	glow.light_specular=.14
	add_child(glow)
	relay=preload("res://scripts/campaign/backline_press.gd").new()
	relay.bracket(self,Vector3(-.642,.821,.21),-PI*.5)
	relay.rotate_object_local(Vector3.RIGHT,-.184)
	relay.issue({},true)
	corridor=MeshInstance3D.new()
	corridor.mesh=QuadMesh.new()
	corridor.mesh.size=Vector2(2,2)
	corridor.extra_cull_margin=1000.
	corridor.hide()
	add_child(corridor)
	shade=preload("res://scripts/campaign/rain_in_reverse.gd").veil(corridor,preload("res://shaders/ward_shadow.gdshader"),2)

static func progress(ward) -> float:
	var x=ward.Space.legacy(ward.c,"B01",ward.bed.position).x
	return clampf((-76.7-x)/TRAVEL,0.,1.)

func present(ward,s: Dictionary,dt: float):
	var c=ward.c
	var viewer=c.game.local_player
	if not is_instance_valid(viewer) or not is_instance_valid(viewer.camera): return
	var to=to_local(viewer.camera.global_position)-Vector3(0,1.48,-.33)
	var view=global_basis.inverse()*viewer.camera.global_basis.z
	var distance=to.length()
	visible=distance<21.
	if not visible: return
	dt=minf(dt,.12)
	age+=dt
	var gaze=view.dot(to.normalized())
	var travel=progress(ward)
	# Both nibs stop on the same beat as the stretcher leaves the yellow square.
	relay.scan(clampf((travel-.19)*1.82,0.,1.))
	var open=s.bed_crossing and not s.bed_clear
	var can_see=open and gaze>.78 and distance<11.5
	if open:
		if can_see:
			if waiting:
				turns+=1
				memory=1.51
				c.game.sound.spatial("lung_spit",global_position+Vector3.UP*1.54,-19.)
			waiting=false
			out_of_sight=0.
		elif travel>.21 and gaze<.48:
			out_of_sight+=dt
			waiting=out_of_sight>.38
		if previous<.251 and travel>=.251 and distance<13.:
			c.game.sound.spatial("lung_drag",global_position+Vector3.UP*1.02,-17.)
		if previous<.513 and travel>=.513 and distance<13.:
			c.game.sound.spatial("lung_draw",global_position+Vector3.UP*1.72,-14.)
	elif not answer and s.bed_clear:
		answer=true
		if previous>=0. and distance<11.:
			c.game.sound.spatial("lung_shutter",global_position+Vector3.UP*.91,-18.)
	previous=travel
	memory=maxf(0.,memory-dt)
	var up=smoothstep(.19,.497,travel)*(1.-smoothstep(.865,.97,travel)) if open else 0.
	var urge=maxf(smoothstep(.15,1.39,memory),1. if waiting else 0.)
	var goal=atan2(to.x,to.z)
	var speed=dt*(1.29 if can_see else 8.61)
	if first or lift<.02: facing=goal
	# Keep the tucks at the foot of the bed on their own side as it turns.
	if absf(facing-goal)>PI:
		goal+=TAU*signf(facing)
	facing=move_toward(facing,clampf(goal,-3.73,3.73),speed)
	first=false
	var rise=up*(.81+.18*urge+.047*sin(age*2.14))
	lift=move_toward(lift,rise,dt*(4.2 if waiting or not open else 1.48))
	var split=(.112+.31*smoothstep(.48,.71,travel)+.61*urge+.12*sin(age*4.31))*smoothstep(.31,.67,lift)
	parted=move_toward(parted,clampf(split,0.,1.),dt*2.21)
	var blink=1.-smoothstep(.033,.138,absf(fposmod(age,3.49)-1.49))
	dye.set_shader_parameter("seconds",age)
	dye.set_shader_parameter("lift",lift)
	dye.set_shader_parameter("facing",facing)
	dye.set_shader_parameter("parted",parted)
	dye.set_shader_parameter("chill",up)
	dye.set_shader_parameter("shut",blink)
	glow.position=Vector3(sin(facing)*.59,1.73,-.33+cos(facing)*.59)
	glow.light_energy=(.19+.061*parted)*lift
	var amount=lift*(1.-smoothstep(4.1,8.2,distance))*(.36+.64*smoothstep(.02,.67,gaze))
	corridor.visible=amount>.014 and c.game.clear_line(viewer.camera.global_position,global_position+Vector3.UP*1.43)
	if corridor.visible:
		shade.set_shader_parameter("under_sheet",global_position+Vector3.UP*1.46)
		shade.set_shader_parameter("weight",amount)
