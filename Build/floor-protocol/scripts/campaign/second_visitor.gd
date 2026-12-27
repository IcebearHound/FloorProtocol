extends MeshInstance3D
## An optional local observation. The ink can move once per visit to the
## district. No inventory, quest, targeting or networking side effects.
const Gate=preload("res://scripts/campaign/sentry_house.gd")
const PRINT=preload("res://shaders/second_visitor.gdshader")
const STEP=.53
const STAIN=preload("res://shaders/water_stair.gdshader")
const SOLE=Vector2(.201,.306)
const DRY=11.5
var trail: Array[MeshInstance3D]=[]
var chapter
var age=-1.
var dwell=0.
var steps=0
var zone_wait=0.
var landing=Vector3.ZERO
var crossing=Vector3.ZERO

func mount(c,booth: Node3D):
	chapter=c
	name="SecondVisitor"
	var paper=QuadMesh.new()
	paper.size=Gate.SIZE
	var ink=ShaderMaterial.new()
	ink.shader=PRINT
	ink.set_shader_parameter(&"woodcut",preload("res://assets/sentry/two.png"))
	ink.set_shader_parameter(&"courtyard",preload("res://assets/sentry/alone.png"))
	paper.material=ink
	mesh=paper
	cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	visibility_range_end=38.
	booth.add_child(self)
	transform=Transform3D(Gate.FRONT,Gate.PAPER+Vector3.FORWARD*.0022)

func studying(p) -> bool:
	var camera=p.camera
	if p.study.phase<.84 or not camera.current: return false
	var toward=global_position-camera.global_position
	if toward.length_squared()>25. or toward.dot(-global_basis.z)<.34: return false
	if toward.dot(-camera.global_basis.z)<.992*toward.length(): return false
	var ray=PhysicsRayQueryParameters3D.create(camera.global_position,global_position,1,[p.get_rid()])
	return p.get_world_3d().direct_space_state.intersect_ray(ray).is_empty()

func _physics_process(delta: float):
	if not is_instance_valid(chapter) or not chapter.active or chapter.paused or chapter.failure or chapter.game.campaign_loading.busy: return
	var p=chapter.game.local_player
	if not is_instance_valid(p): return
	if age<0. and (chapter.game.ui_block or not p.camera.current or chapter.public.get("stage","")!="home"):
		dwell=0.
		return
	if age<0.:
		zone_wait-=delta
		if zone_wait>0.: return
		if p.global_position.distance_squared_to(global_position)>43.:
			dwell=0.
			zone_wait=.24
			return
		if not studying(p):
			dwell=0.
			return
		dwell+=delta
		if dwell<.83: return
		age=0.
		# Keep a world-space path even if the player wheels round or runs.
		landing=p.global_position
		crossing=p.camera.global_basis.z
		crossing.y=0.
		crossing=crossing.normalized()
	age+=delta
	if age-delta<STEP*3.:
		mesh.material.set_shader_parameter(&"passing",minf(1.,age/(STEP*3.)))
	if steps<3 and age>=(float(steps)+.78)*STEP:
		var heel=landing+crossing*(.36+steps*.71)+Vector3.UP.cross(crossing)*(.31 if steps==1 else .48)
		leave_print(p,heel)
		chapter.game.sound.spatial("step_wet",heel,-16.+steps*1.45)
		steps+=1
	if age>=DRY or (age>=STEP*3. and trail.is_empty()):
		for mark in trail: mark.queue_free()
		trail.clear()
		set_physics_process(false)
	elif age>DRY-3.:
		for i in trail.size():
			trail[i].material_override.set_shader_parameter(&"dry",smoothstep(DRY-3.+.47*i,DRY-1.+.47*i,age))

# Only leave a contact on a real walkable surface. The path can straddle
# the raised verge: never project over a kerb or onto the side of a wall.
func leave_print(p,at: Vector3):
	var space=p.get_world_3d().direct_space_state
	var right=crossing.cross(Vector3.UP)
	var step_basis=Basis(right,crossing,Vector3.UP)*Basis(Vector3.BACK,-.098 if steps==1 else .106)
	var y=at.y
	for probe in [Vector2.ZERO,Vector2(-1,-1),Vector2(1,-1),Vector2(-1,1),Vector2.ONE]:
		var edge=probe*SOLE*.5
		var spot=at+step_basis*Vector3(edge.x,edge.y,0.)
		var ray=PhysicsRayQueryParameters3D.create(spot+Vector3.UP*.55,spot+Vector3.DOWN*.55,1,[p.get_rid()])
		var contact=space.intersect_ray(ray)
		if contact.is_empty() or contact.normal.y<.999 or not contact.collider is StaticBody3D: return
		if probe==Vector2.ZERO:
			y=contact.position.y
			if absf(y-at.y)>.22: return
		elif absf(contact.position.y-y)>.004: return
	var mark=MeshInstance3D.new()
	mark.name="Crossing%d"%steps
	var skin=QuadMesh.new()
	skin.size=SOLE
	mark.mesh=skin
	mark.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mark.gi_mode=GeometryInstance3D.GI_MODE_DISABLED
	var damp=ShaderMaterial.new()
	damp.shader=STAIN
	damp.set_shader_parameter(&"fogged",preload("res://assets/fieldwork/carriage_condensation.png"))
	damp.set_shader_parameter(&"wet",.79)
	damp.set_shader_parameter(&"toe",-1. if steps==1 else 1.)
	mark.material_override=damp
	add_child(mark)
	mark.global_transform=Transform3D(step_basis,Vector3(at.x,y+.005,at.z))
	trail.append(mark)
