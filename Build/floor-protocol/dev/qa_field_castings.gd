extends SceneTree
## Isolated bench for the two moving parts. Gameplay still owns the charge,
## hand contact and door; qa_five_day_refuge_pressure covers their real use.
const Stop=preload("res://scripts/campaign/refuge_stops.gd")
const Meter=preload("res://scripts/campaign/field_hardware.gd")
const Castings=preload("res://scripts/campaign/casting_surface.gd")
var failures=[]
var checks=0
var out=""
var camera: Camera3D

func _initialize(): call_deferred("run")
func check(ok: bool,label: String):
	checks+=1
	if not ok:
		failures.append(label)
		print("FAIL ",label)

func shot(tag: String):
	if DisplayServer.get_name()=="headless" or out.is_empty(): return
	for i in 6: await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_webp(out+"/"+tag+".webp",true,.94)

func run():
	root.unfocusable=true
	out=OS.get_environment("FLOOR_PROTOCOL_QA_DIR")
	var meter=Meter.new(); root.add_child(meter)
	for color in Meter.SKINS:
		var first=meter.plate(meter,Vector3.ZERO,Vector3.ONE*.1,color)
		var second=meter.plate(meter,Vector3.ZERO,Vector3.ONE*.1,color)
		var material=first.material_override
		check(material==second.material_override and material.albedo_texture==Castings.COATS[Meter.SKINS[color]][0],"housing shares its correct stock material")
		var bulb=meter.lit(second,Meter.GREEN)
		check(material!=bulb and bulb.albedo_color==color and not bulb.albedo_texture and not material.emission_enabled and bulb.emission_enabled,"live signal remains independent of housing")
	meter.free()
	camera=Camera3D.new(); root.add_child(camera); camera.fov=51; camera.near=.02
	var studio=Environment.new(); studio.background_mode=Environment.BG_COLOR
	studio.background_color=Color("22262a")
	studio.ambient_light_source=Environment.AMBIENT_SOURCE_COLOR
	studio.ambient_light_color=Color("e6e9f1"); studio.ambient_light_energy=.53
	camera.environment=studio; camera.current=true
	var top=DirectionalLight3D.new(); root.add_child(top)
	top.light_energy=1.22; top.rotation_degrees=Vector3(-47,136,0)
	var bounce=DirectionalLight3D.new(); root.add_child(bounce)
	bounce.light_color=Color("bfdef1"); bounce.light_energy=.63; bounce.rotation_degrees=Vector3(7,-96,0)
	var holder=Node3D.new(); root.add_child(holder)
	for shutter in [false,true]:
		var assembly=Stop.new(); assembly.build(holder,Vector3.ZERO,shutter)
		var tag="rail" if shutter else "bolt"
		var state={"breached":false,"hit_at":-100.,"charge":0.,"uses":0,"fraction":0.}
		var pieces=assembly.find_children("*","MeshInstance3D",true,false)
		var faces=0
		for n in pieces: faces+=n.mesh.get_surface_count()
		check(pieces.size()==9 and faces<=25,tag+" grouped meshes and independent lamps")
		print("MACHINE ",tag," nodes=",pieces.size()," surfaces=",faces)
		var origin=Vector3(0,.104,.015) if shutter else Vector3(0,-.25,.02)
		camera.global_position=assembly.to_global(Vector3(.43,.26,1.46) if shutter else Vector3(-.47,.24,1.6))
		camera.look_at(assembly.to_global(origin))
		for phase in [[0.,0.,0,"待 落"],[.47,30.,0,"下 压"],[1.,30.,5,"锁 定"],[1.,5.,1,"松 动"],[0.,0.,0,"脱 开"]]:
			state.fraction=phase[0]; state.charge=phase[1]
			if state.charge>0: state.uses=1
			assembly.present(state,1.,true)
			var t=smoothstep(0.,1.,state.fraction)
			var where=Vector3(.065,-.255*t,.195)
			if shutter: where=Vector3(-.52,-.12,.074)+Basis(Vector3.BACK,.48*(1.-t))*Vector3(.58,0,.183)
			check(assembly.visible and assembly.to_local(assembly.grip.global_position).is_equal_approx(where),tag+" actual press anchor "+phase[3])
			check(assembly.flag.text==phase[3] and assembly.pressure.filter(func(pin):return pin.emission!=Color.BLACK).size()==phase[2],tag+" replicated state "+phase[3])
			if assembly.state in [0,2]: await shot(tag+str(assembly.state))
		state.breached=true; assembly.present(state,1.25,true)
		check(not assembly.visible,"breached machine leaves the opening: "+tag)
		assembly.free()
	holder.free()
	print("FIELD_CASTINGS ",checks," checks ",failures.size()," failures")
	quit(0 if failures.is_empty() else 1)
