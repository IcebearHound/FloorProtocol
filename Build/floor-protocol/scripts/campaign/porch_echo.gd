extends RefCounted
## The previous night's runner is visible only to the person at the
## peephole. The actual caller, the ticket and his answer never change.
const Avatar=preload("res://scripts/staff_avatar.gd")
const Listen=preload("res://scripts/campaign/second_stride.gd").Listen
var visitor
var lean
var distant=false
var peeked=false
var mark=Vector3.ZERO
var elapsed=0.
var spent=false

func dismiss():
	if is_instance_valid(visitor): visitor.queue_free()
	visitor=null; lean=null

func reset():
	dismiss()
	elapsed=0.; spent=false; peeked=false

func enter(w,night: Dictionary,body):
	distant=float(night.alley.get("wedged_until",-1.))>=0.
	# The pavement beyond the porch is lower than the step beneath
	# the clerk. Sample it at the actual mark, never carry his height out.
	mark=body.global_position+(Vector3(-2.48,0,4.15) if distant else Vector3(-.345,0,.69))
	var ray=PhysicsRayQueryParameters3D.create(mark+Vector3.UP*.65,mark-Vector3.UP*1.65,1)
	var floor_hit=body.get_world_3d().direct_space_state.intersect_ray(ray)
	if not floor_hit.is_empty(): mark.y=floor_hit.position.y
	visitor=Avatar.new(); visitor.name="OutsideTheFrame"
	w.root.add_child(visitor); visitor.remove_from_group("dialogue_actors")
	visitor.add_to_group(preload("res://scripts/campaign/moving_receivers.gd").GHOST)
	visitor.build(false,3,night.actors.alley_figure.skin)
	var skin=visitor.skeleton
	if is_instance_valid(skin):
		lean=Listen.new(); lean.body=visitor; skin.add_child(lean)
		for i in skin.get_bone_count():
			if visitor.Motion.tag(skin.get_bone_name(i))=="head":
				lean.head=i; break
	var eye=OmniLight3D.new(); visitor.add_child(eye)
	eye.position=Vector3(.21,1.92,.61); eye.light_color=Color("c4f5f0")
	eye.light_energy=.47; eye.omni_range=1.26

func tick(w,body,delta: float):
	if spent: return
	var c=w.c; var f=c.public.five_day; var lens=c.actions.lens
	if f.event!="D3-01" or f.done.has("hospital") or not is_instance_valid(lens) or not lens.visible or not is_instance_valid(lens.camera) or not lens.camera.current or not is_instance_valid(body):
		if is_instance_valid(visitor):
			spent=true; dismiss()
		return
	if not f.done.has("ask") or not f.world.has("alley") or not f.world.actors.has("alley_figure"): return
	if c.paused or c.failure: return
	# A sighting is earned by actually leaning over the collection slip.
	# No timer while reading, and no pop in/out in the wide view.
	var inspecting=lens.zoom and lens.camera.fov<55.
	if not is_instance_valid(visitor):
		if not inspecting: return
		enter(w,f.world,body)
	if inspecting and peeked:
		spent=true; dismiss(); return
	if not lens.zoom:
		peeked=true; elapsed+=delta
	var slide=smoothstep(.04,.68,elapsed)
	visitor.global_position=mark
	if not distant: visitor.global_position.x+=.31*(1.-slide)
	var aim=lens.camera.global_position-visitor.global_position
	visitor.rotation.y=atan2(aim.x,aim.z)
	if is_instance_valid(lean): lean.tilt=-.46*slide
