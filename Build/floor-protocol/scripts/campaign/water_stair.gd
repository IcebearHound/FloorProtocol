extends Node3D
## What remained after the fourth night's evacuation of the house.
## Each stain belongs to a real surface. Nothing here can award a search.
const FILM=preload("res://shaders/water_stair.gdshader")
const Space=preload("res://scripts/campaign/campaign_space.gd")
const TASKS=["sweep_lower","sweep_0","sweep_1","sweep_2"]
const KEYS=["five_clear_lower","five_clear_room_0","five_clear_room_1","five_clear_room_2"]
const PLACES=["楼梯踏步","西卧电视","南卧床脚","北卧枕头"]
const TARGETS=[Vector3(-10.745,1.023,-24.04),Vector3(-14.032,5.319,-23.318),Vector3(-8.873,3.9,-28.136),Vector3(-11.188,4.665,-19.215)]
const FIT=[Vector3(.689,.393,.677),Vector3(.117,.647,1.086),Vector3(.765,.17,.465),Vector3(.446,.29,.59)]
const SCREEN=Vector3(-13.9467,5.3197,-23.3181)
const SOUNDS=["step_wet","cloth","bed_drip","bed_ring"]
const GAIN=[-13.,-15.,-9.,-19.]
var c
var marks=[[],[],[],[]]
var timers=[-1.,-1.,-1.,-1.]
var checked=[false,false,false,false]
var next_foot=2
var echo_minute=0

func place(at: Vector3) -> Vector3:
	return Space.point(c,"A02",at)

func setup(world):
	c=world.c
	name="WaterStair"
	world.root.add_child(self)
	var facts=c.public.five_day
	echo_minute=(world.Rules.minute(c.public)+2)%1440
	for i in TASKS.size():
		# Existing checkpoints retain the marks but never replay the discovery.
		checked[i]=facts.done.has(TASKS[i])
		if checked[i]: timers[i]=9.
		var target=c.targets[KEYS[i]]
		target.position=place(TARGETS[i])
		target.get_child(0).shape=BoxShape3D.new()
		target.get_child(0).shape.size=FIT[i]
		if target.has_meta("reach_extent"): target.remove_meta("reach_extent")
		target.set_meta("title",PLACES[i])
	if checked[0]: next_foot=5
	if DisplayServer.get_name()=="headless": return
	for i in 5:
		var x=-10.454-.2845*i+[.008,-.005,.013,-.007,.019][i]
		var height=.690+.20942*i
		var face=film(0,Vector3(x,height,-24.02+[.08,-.146,.044,-.104,.117][i]),Vector2(.198,.26))
		face.rotation.y=PI*.5+[.094,-.146,.059,-.016,.196][i]
		face.material_override.set_shader_parameter("toe",-1. if i%2 else 1.)
		face.material_override.set_shader_parameter("footfall",delay(i))
	var pane=film(1,SCREEN,Vector2(1.155,.658))
	pane.rotation=Vector3(0.,-PI*.5,0.)
	film(2,Vector3(-8.892,3.808,-28.109),Vector2(1.15,.912))
	# Follow the exact mattress folds, rather than floating a rectangle
	# above the pillow. Parent ownership is the campaign, not the house.
	var home=c.map.get_node("Buildings/HouseA")
	var linen=preload("res://scripts/campaign/residential_objects.gd").new()
	var dent=preload("res://scripts/campaign/residential_finish.gd").north_pillow(linen,-1)
	var crease=piece(3,linen.bake())
	crease.global_transform=home.global_transform
	crease.global_position.y+=.003
	crease.material_override.set_shader_parameter("dent",crease.to_global(dent))
	var h=echo_minute/60
	var m=echo_minute%60
	crease.material_override.set_shader_parameter("clock_digits",Vector4(h/10,h%10,m/10,m%10))

static func residue(spot: int) -> ShaderMaterial:
	var coat=ShaderMaterial.new()
	coat.shader=FILM
	coat.set_shader_parameter("kind",spot)
	coat.set_shader_parameter("fogged",preload("res://assets/fieldwork/carriage_condensation.png"))
	coat.set_shader_parameter("palm",preload("res://assets/ui/registry/rain/palm.png"))
	if spot==1: coat.set_shader_parameter("tenant",preload("res://assets/fieldwork/listener.png"))
	return coat

func piece(spot: int,mesh: Mesh) -> MeshInstance3D:
	var mark=MeshInstance3D.new()
	mark.mesh=mesh
	mark.name="Residue%d_%d"%[spot,marks[spot].size()]
	mark.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mark.gi_mode=GeometryInstance3D.GI_MODE_DISABLED
	mark.material_override=residue(spot)
	mark.hide()
	add_child(mark)
	marks[spot].append(mark)
	return mark

func film(index: int,at: Vector3,span: Vector2) -> MeshInstance3D:
	var plane=QuadMesh.new()
	plane.size=span
	var node=piece(index,plane)
	node.position=place(at)
	node.rotation.x=-PI*.5
	return node

func delay(i: int) -> float:
	return [0.,0.,.23,.68,1.22][i]

func _process(dt: float):
	if not is_instance_valid(c) or not c.active or get_parent().is_queued_for_deletion(): return
	var f=c.public.get("five_day",{})
	if f.get("event","")!="D4-04":
		queue_free()
		return
	if c.paused or c.failure or DisplayServer.get_name()=="headless": return
	var p=c.game.local_player
	if not is_instance_valid(p): return
	for i in TASKS.size():
		var show_now=i==0 or f.done.has(TASKS[0])
		if not show_now: continue
		var target=c.targets[KEYS[i]]
		var close=p.global_position.distance_squared_to(target.global_position)<36.
		if not checked[i] and f.done.has(TASKS[i]):
			checked[i]=true
			timers[i]=0.
			if close: c.game.sound.spatial(SOUNDS[i],target.global_position,GAIN[i])
		if timers[i]>=0. and timers[i]<9.:
			timers[i]+=dt
			if i==0 and next_foot<5 and timers[i]>=delay(next_foot):
				if close: c.game.sound.spatial("step_wet",marks[0][next_foot].global_position,-13.-next_foot*1.21)
				next_foot+=1
		var glint=0.
		var light=0.
		if close:
			var ray=(target.global_position-p.camera.global_position).normalized()
			glint=smoothstep(.61,.952,ray.dot(-p.camera.global_basis.z))
			light=glint if p.effective_flashlight() else 0.
		for node in marks[i]:
			if node.visible!=close: node.visible=close
			if not close: continue
			node.material_override.set_shader_parameter("age",timers[i])
			node.material_override.set_shader_parameter("beam",light)
			node.material_override.set_shader_parameter("wet",glint)
