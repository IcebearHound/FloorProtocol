extends SceneTree
## Render the live keepers in flat daylight, not in a specially lit cutscene.
## --resolution 1600x1000 --script res://dev/qa_rain_tailoring.gd
## FLOOR_PROTOCOL_QA_DIR selects a private folder for the review stills.
const Actor=preload("res://scripts/campaign/rain_keeper.gd")
const Rig=Actor.Rig
var gallery: Node3D
var cam: Camera3D
var actors=[]
var failures=0
var frames=0
var error=0.
var clearance=10.
var folder=""
var render=false

func _initialize(): start.call_deferred()

func check(ok: bool,message: String):
	if ok: return
	failures+=1
	if failures<=6: print("FAIL ",message)

func still(label: String):
	if not render or folder.is_empty(): return
	for i in 3: await process_frame
	await RenderingServer.frame_post_draw
	var im=root.get_texture().get_image()
	check(im and im.save_png(folder.path_join(label+".png"))==OK,"capture "+label)

func lens(at: Vector3,target: Vector3,angle: float):
	cam.position=at
	cam.fov=angle
	cam.look_at(target)

func measure(m: Actor):
	# Check the actual shaft, not a wrist socket. The bone frame flips
	# independently of the canopy when the pale figure points it down.
	var palm=m.limbs[0].hand
	var bail=m.limbs[1].hand
	error=maxf(error,palm.to_global(Rig.HANDLE).distance_to(m.cane.global_position))
	error=maxf(error,bail.to_global(Rig.LOOP+Vector3(.021,-.067,-.007)).distance_to(m.chime.global_position))
	error=maxf(error,m.strap.global_position.distance_to(m.cane.to_global(Vector3.DOWN*.184)))
	clearance=minf(clearance,m.cane.to_global(Vector3.UP*1.008).y)
	clearance=minf(clearance,m.chime.to_global(Vector3.DOWN*.33).y)
	check(m.suit.get_bone_count()==Rig.COUNT,"complete garment binding")
	for arm in m.limbs:
		var id=Rig.CANE_CUFF if arm.side<0 else Rig.BELL_CUFF
		var at=Rig.socket(arm.side)+Vector3.DOWN*(Rig.UPPER+Rig.LOWER)
		var endpoint=m.hips.to_global(m.suit.get_bone_pose(id)*at)
		error=maxf(error,endpoint.distance_to(arm.hand.global_position))
		check(arm.hand.global_transform.is_finite(),"finite arm pose")
	frames+=1

func studio():
	gallery=Node3D.new()
	root.add_child(gallery)
	cam=Camera3D.new()
	gallery.add_child(cam)
	cam.current=true
	var light=DirectionalLight3D.new()
	gallery.add_child(light)
	light.shadow_enabled=true
	light.rotation_degrees=Vector3(-51,-43,0)
	light.light_energy=1.07
	light.light_color=Color("ffebce")
	light.directional_shadow_max_distance=12.
	var fill=OmniLight3D.new()
	gallery.add_child(fill)
	fill.position=Vector3(2,1.74,-.8)
	fill.light_color=Color("b1cbef")
	fill.omni_range=7.
	fill.light_energy=5.
	var env=Environment.new()
	env.background_mode=Environment.BG_COLOR
	env.background_color=Color("768a93")
	env.ambient_light_source=Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color=Color("dae6e4")
	env.ambient_light_energy=.57
	cam.environment=env
	var floor_mesh=MeshInstance3D.new()
	gallery.add_child(floor_mesh)
	floor_mesh.mesh=PlaneMesh.new()
	floor_mesh.mesh.size=Vector2(55,78)
	var mat=StandardMaterial3D.new()
	mat.albedo_color=Color("464849")
	floor_mesh.material_override=mat
	for pale in [false,true]:
		var m=Actor.new()
		gallery.add_child(m)
		m.position=Vector3(.92 if pale else -.83,0.,0.)
		m.dress(pale)
		actors.append(m)
		for part in m.draw_parts:
			check(part.mesh and part.mesh.get_surface_count()>0,"mesh "+str(part.name))

func start():
	render=DisplayServer.get_name()!="headless"
	folder=OS.get_environment("FLOOR_PROTOCOL_QA_DIR")
	if render: root.msaa_3d=Viewport.MSAA_4X
	studio()
	var clock=0.
	var red=actors[0]; var white=actors[1]
	lens(Vector3(.8,1.53,3.36),Vector3(0,1.16,0),46.)
	var planted=[]
	for mood in ["waiting","closing","held","strike","call","rush","lost","retreat"]:
		for j in 38:
			var delta=.079 if mood=="closing" else .184 if mood=="rush" else 0.
			red.position=Vector3(-.83,0.,(j-37)*delta)
			white.position=red.position+Vector3(1.75,0.,0.)
			red.rotation.y=.13; white.rotation.y=-.49
			clock+=.016
			for actor in actors:
				actor.animate(clock,mood,.28)
				measure(actor)
			if mood=="held":
				for side in 2:
					check(planted[side].distance_to(red.limbs[side].boot.global_position)<.0005,"a watched foot slid")
		if mood=="closing":
			for arm in red.limbs: planted.append(arm.boot.global_position)
		await still(mood)
	for m in actors:
		m.rotation.y=0.
		m.position=Vector3.ZERO
		m.visible=false
	for m in actors:
		m.visible=true
		for i in 32:
			clock+=.017
			m.animate(clock,"held" if not m.washed else "waiting",.16)
		var target=m.head.to_global(Vector3(0,.091,.07))
		lens(target+Vector3(.217,.026,.917),target,27.)
		await still("ash" if m.washed else "ink")
		lens(Vector3(.507,1.31,1.65),Vector3(0,1.16,.12),45.)
		await still("ash-belt" if m.washed else "ink-belt")
		lens(Vector3(-1.94,1.74,2.09),Vector3(0,1.19,.1),49.)
		await still("ash-side" if m.washed else "ink-side")
		m.visible=false
	for i in 2:
		actors[i].position=Vector3(i*1.58-.76,0,0)
		actors[i].visible=true
		for k in 59:
			clock+=.016
			actors[i].animate(clock,"waiting",.1)
	lens(Vector3(.83,1.62,-3.55),Vector3(0,1.21,0),45.)
	await still("back")
	lens(Vector3(-.43,3.88,1.23),Vector3(-.78,2.,0),43.)
	await still("ribs")
	lens(Vector3(.8,1.53,3.36),Vector3(0,1.16,0),46.)
	for amount in [.19,.36,.52,.71,.99,0.]:
		for actor in actors:
			actor.dissolve(amount)
			check(actor.seep.is_empty()==(amount==0.),"the surface change is reversible")
			check(absf(actor.cloth.get_shader_parameter("runoff").w-amount)<.001,"the umbrella follows the waterline")
			if amount==0.:
				for part in actor.draw_parts:
					if part==actor.paper: continue
					for i in part.mesh.get_surface_count():
						var mat=part.get_active_material(i)
						check(mat==actor.hair or mat==part.mesh.surface_get_material(i),"exit restores the real surfaces")
		await still("wash-%02d"%roundi(amount*100.))
	check(error<.0005,"hands and cuffs drifted")
	check(clearance>.005,"the ferrule or bell crosses the ground")
	print("RAIN tailoring ",frames," poses, drift=",error," m, clearance=",clearance," m, failures=",failures)
	gallery.queue_free()
	await process_frame
	quit(int(failures>0))
