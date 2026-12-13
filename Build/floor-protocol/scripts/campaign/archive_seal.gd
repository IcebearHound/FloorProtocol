extends "res://scripts/campaign/field_hardware.gd"
## Pressure interlock and numbered dossier. Their poses follow the host,
## including partial dial settings in a rolling save or another player's pull.
const Pair=preload("res://scripts/campaign/double_entry.gd")
var knobs=[]
var lamps=[]
var restraint: Node3D
var folder
var bulb: OmniLight3D
var lock_lamp: StandardMaterial3D
var live=false

func disk(root: Node3D,at: Vector3,radius: float,color: Color,depth: float):
	var obj=MeshInstance3D.new()
	var shape=CylinderMesh.new()
	shape.top_radius=radius; shape.bottom_radius=radius; shape.height=depth; shape.radial_segments=24
	obj.mesh=shape
	obj.material_override=palette[color]
	root.add_child(obj); obj.position=at; obj.rotation.x=PI/2.

func build(g):
	var face=mount(self,g.world.targets[Pair.STATION].position,-PI/2)
	plate(face,Vector3(0,0,.024),Vector3(.79,.62,.09),CAST)
	plate(face,Vector3(0,0,.065),Vector3(.745,.565,.03),INK)
	plate(face,Vector3(0,.21,.085),Vector3(.67,.083,.007),TEAL)
	print_on(face,Vector3(0,.212,.09),"06    /    档案气压",.06)
	plate(face,Vector3(0,-.226,.085),Vector3(.69,.02,.01),TRIM)
	for i in 3:
		var x=(i-1)*.225
		disk(face,Vector3(x,.012,.09),.099,TRIM,.02)
		disk(face,Vector3(x,.012,.1),.086,INK,.02)
		var knob=mount(face,Vector3(x,.012,.123))
		knobs.append(knob)
		disk(knob,Vector3.ZERO,.059,CAST,.05)
		plate(knob,Vector3(0,.043,.028),Vector3(.012,.046,.008),PAPER)
		print_on(face,Vector3(x,.135,.091),"ABC"[i],.043)
		for angle in 4:
			var tick=mount(face,Vector3(x,.012,.117))
			tick.rotation.z=angle*PI/2.
			plate(tick,Vector3(0,.075,0),Vector3(.006,.011,.004),PAPER)
		lamps.append(lit(plate(face,Vector3(x,-.145,.091),Vector3(.117,.025,.014),WIRE),GOLD))
	light(face,Vector3(0,.23,.41),Color("f9eacb"),.56,1.48)
	var desk=mount(self,g.world.labels.archive_box.global_position+Vector3.DOWN*.008,PI/2)
	plate(desk,Vector3.ZERO,Vector3(.59,.095,.475),CAST)
	plate(desk,Vector3(0,.14,-.072),Vector3(.47,.233,.13),TEAL)
	plate(desk,Vector3(0,.182,.014),Vector3(.446,.35,.022),INK).rotation.x=-.53
	restraint=mount(desk,Vector3(0,.267,.012))
	plate(restraint,Vector3.ZERO,Vector3(.442,.053,.039),TRIM)
	plate(restraint,Vector3(.0,0,.022),Vector3(.412,.028,.006),WIRE)
	lock_lamp=lit(plate(desk,Vector3(0,0,.241),Vector3(.262,.021,.011),WIRE),WIRE)
	folder=preload("res://scripts/facility_dossier.gd").new()
	desk.add_child(folder); folder.build(); folder.scale=Vector3.ONE*1.32
	bulb=light(desk,Vector3(.18,.53,.45),Color("ffe8b5"),.7,1.55)
	hide()

func sync(g,delta):
	var s=g.state
	var ready=Pair.active(s)
	visible=ready
	if ready!=live:
		live=ready
		var wall=g.world.targets[Pair.STATION]
		if live:
			wall.reach=1.95; wall.front=Vector3.LEFT
			g.world.targets.archive.reach=1.9
		else:
			wall.erase("reach"); wall.erase("front")
			g.world.targets.archive.erase("reach")
	if not live: return
	var job=s.orders[Pair.LOCK]
	for i in 3:
		knobs[i].rotation.z=lerp_angle(knobs[i].rotation.z,-job.values[i]*PI/2.,minf(1.,delta*18.))
		var j=(i+1)%3
		var match_pair=job.values[i]+job.values[j]==job.code[i]+job.code[j]
		var col=GREEN if job.done or (job.seen and match_pair) else GOLD if job.seen else CAST
		lamps[i].albedo_color=col; lamps[i].emission=col
	var pull=0.
	for member in g.players.values():
		if member.hold_key=="archive": pull=maxf(pull,smoothstep(0.,Pair.DRAW_TIME,member.hold_progress))
	var sealed=not Pair.sealed(s)
	folder.visible=not s.archive_done
	folder.serial.text=s.double_entry.stamp
	folder.position=Vector3(0,.235+.13*pull,.079+.15*pull)
	folder.rotation.x=-.53+.18*pull
	restraint.position.y=move_toward(restraint.position.y,.267 if sealed else .072,delta*.51)
	lock_lamp.emission=WIRE if sealed else GREEN
	lock_lamp.albedo_color=lock_lamp.emission
	bulb.light_energy=.17 if sealed or s.archive_done else .45
